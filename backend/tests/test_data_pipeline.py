"""Tests for the deterministic simulator and seeder (backend/data/data_pipeline.py)."""

from __future__ import annotations

from datetime import timedelta
from pathlib import Path

import duckdb
import pytest

from data import catalog, data_pipeline
from data.data_pipeline import (
    BUSINESS_AS_OF,
    CALENDAR_END,
    HISTORY_END,
    HISTORY_START,
    RANDOM_SEED,
    build_database,
    is_already_seeded,
)
from data.passwords import hash_password, verify_password
from tests.conftest import TEST_DEMO_PASSWORD

N_SERIES = len(catalog.BRANCHES) * len(catalog.SKUS)
N_DAYS = (HISTORY_END - HISTORY_START).days + 1


def _scalar(db: duckdb.DuckDBPyConnection, sql: str):
    return db.execute(sql).fetchone()[0]


def _fingerprint(path: Path) -> tuple:
    """Order-independent content hash of every simulated table."""
    with duckdb.connect(str(path), read_only=True) as con:
        return tuple(
            con.execute(f"SELECT COUNT(*), SUM(hash(COLUMNS(*))) FROM {table}").fetchone()
            for table in (
                "daily_sales",
                "sim_diagnostics",
                "inventory_snapshots",
                "calendar_days",
                "skus",
                "branches",
            )
        )


def test_row_counts_match_spec(db):
    assert N_DAYS == 730
    assert _scalar(db, "SELECT COUNT(*) FROM branches") == 5
    assert _scalar(db, "SELECT COUNT(*) FROM skus") == 50
    assert _scalar(db, "SELECT COUNT(*) FROM daily_sales") == N_DAYS * N_SERIES == 182_500
    assert _scalar(db, "SELECT COUNT(*) FROM sim_diagnostics") == 182_500
    assert _scalar(db, "SELECT COUNT(*) FROM inventory_snapshots") == N_SERIES
    assert _scalar(db, "SELECT COUNT(DISTINCT sale_date) FROM daily_sales") == N_DAYS
    assert db.execute("SELECT MIN(sale_date), MAX(sale_date) FROM daily_sales").fetchone() == (
        HISTORY_START,
        HISTORY_END,
    )


def test_sku_mix_and_domain_rules(db):
    rows = db.execute(
        "SELECT sku_id, category, is_perishable, shelf_life_days, barcode, "
        "unit_cost, selling_price FROM skus"
    ).fetchall()
    perishable = [r for r in rows if r[2]]
    assert len(perishable) == 25 and len(rows) - len(perishable) == 25
    assert all(2 <= r[3] <= 5 for r in perishable)
    assert all(r[3] >= 30 for r in rows if not r[2])
    assert {r[1] for r in rows} == set(catalog.CATEGORIES)
    barcodes = [r[4] for r in rows]
    assert len(set(barcodes)) == 50
    for code in barcodes:
        assert code.startswith("2") and len(code) == 13
        assert catalog.ean13_check_digit(code[:12]) == code[12]
    assert all(r[6] > r[5] > 0 for r in rows)


def test_calendar_covers_history_and_forecast_horizon(db):
    first, last, n = db.execute(
        "SELECT MIN(cal_date), MAX(cal_date), COUNT(*) FROM calendar_days"
    ).fetchone()
    assert first == HISTORY_START and last == CALENDAR_END
    assert n == (CALENDAR_END - HISTORY_START).days + 1
    assert last >= BUSINESS_AS_OF + timedelta(days=30)
    bad_payday = _scalar(
        db,
        """
        SELECT COUNT(*) FROM calendar_days
        WHERE is_payday <> (EXTRACT(DAY FROM cal_date) >= 25 OR EXTRACT(DAY FROM cal_date) <= 2)""",
    )
    assert bad_payday == 0
    seasons = {
        r[0]
        for r in db.execute(
            "SELECT DISTINCT season_label FROM calendar_days WHERE season_label IS NOT NULL"
        ).fetchall()
    }
    assert {"ramadan", "pre_lebaran", "lebaran_week", "year_end", "school_break"} <= seasons
    assert (
        _scalar(
            db,
            "SELECT COUNT(*) FROM calendar_days WHERE is_holiday "
            f"AND cal_date <= DATE '{HISTORY_END}'",
        )
        >= 25
    )
    mismatched_flags = _scalar(
        db,
        """
        SELECT COUNT(*) FROM daily_sales d JOIN calendar_days c ON c.cal_date = d.sale_date
        WHERE d.is_payday <> c.is_payday OR d.is_holiday <> c.is_holiday""",
    )
    assert mismatched_flags == 0


def test_inventory_flow_balances_every_day(db):
    assert (
        _scalar(
            db,
            """
        SELECT COUNT(*) FROM daily_sales
        WHERE closing_stock_qty <> opening_stock_qty + received_qty - observed_sales_qty - waste_qty
           OR (stockout_flag AND closing_stock_qty <> 0)""",
        )
        == 0
    )


def test_sales_are_censored_and_latent_demand_is_consistent(db):
    violations = db.execute("""
        SELECT
          SUM(CASE WHEN d.observed_sales_qty > g.latent_demand_qty THEN 1 ELSE 0 END),
          SUM(CASE WHEN g.lost_sales_qty <> g.latent_demand_qty - d.observed_sales_qty
                   THEN 1 ELSE 0 END),
          SUM(CASE WHEN NOT d.stockout_flag AND g.lost_sales_qty <> 0 THEN 1 ELSE 0 END),
          SUM(CASE WHEN d.stockout_flag
                    AND d.observed_sales_qty <> d.opening_stock_qty + d.received_qty
                   THEN 1 ELSE 0 END)
        FROM daily_sales d JOIN sim_diagnostics g USING (sale_date, branch_id, sku_id)
    """).fetchone()
    assert violations == (0, 0, 0, 0)
    assert _scalar(db, "SELECT SUM(lost_sales_qty) FROM sim_diagnostics") > 0


def test_stockouts_and_waste_rates_are_realistic(db):
    chain_stockout, perishable_stockout, non_perishable_stockout = db.execute("""
        SELECT AVG(d.stockout_flag::INT),
               AVG(d.stockout_flag::INT) FILTER (WHERE s.is_perishable),
               AVG(d.stockout_flag::INT) FILTER (WHERE NOT s.is_perishable)
        FROM daily_sales d JOIN skus s USING (sku_id)""").fetchone()
    assert 0.03 <= chain_stockout <= 0.15
    assert perishable_stockout > non_perishable_stockout
    perishable_waste_rate, non_perishable_waste = db.execute("""
        SELECT SUM(d.waste_qty) FILTER (WHERE s.is_perishable) * 1.0
                 / SUM(d.waste_qty + d.observed_sales_qty) FILTER (WHERE s.is_perishable),
               SUM(d.waste_qty) FILTER (WHERE NOT s.is_perishable)
        FROM daily_sales d JOIN skus s USING (sku_id)""").fetchone()
    assert 0.04 <= perishable_waste_rate <= 0.15
    assert non_perishable_waste == 0


def test_retail_effects_are_visible_in_observed_sales(db):
    payday, other = db.execute("""
        SELECT AVG(observed_sales_qty) FILTER (WHERE is_payday),
               AVG(observed_sales_qty) FILTER (WHERE NOT is_payday) FROM daily_sales""").fetchone()
    assert payday > other * 1.03

    def weekday_vs_weekend(branch_id: str) -> float:
        weekday, weekend = db.execute(f"""
            SELECT AVG(observed_sales_qty) FILTER (WHERE EXTRACT(ISODOW FROM sale_date) <= 5),
                   AVG(observed_sales_qty) FILTER (WHERE EXTRACT(ISODOW FROM sale_date) >= 6)
            FROM daily_sales WHERE branch_id = '{branch_id}'""").fetchone()
        return weekday / weekend

    assert weekday_vs_weekend("BR01") > 1.2  # office: weekday trade
    assert weekday_vs_weekend("BR04") < 0.9  # mall: weekend trade
    holiday, normal = db.execute("""
        SELECT AVG(observed_sales_qty) FILTER (WHERE is_holiday),
               AVG(observed_sales_qty) FILTER (WHERE NOT is_holiday)
        FROM daily_sales WHERE branch_id = 'BR01'""").fetchone()
    assert holiday < normal * 0.8
    lebaran, rest = db.execute("""
        SELECT AVG(d.observed_sales_qty) FILTER (WHERE c.season_label = 'lebaran_week'),
               AVG(d.observed_sales_qty)
                 FILTER (WHERE c.season_label IS DISTINCT FROM 'lebaran_week')
        FROM daily_sales d JOIN calendar_days c ON c.cal_date = d.sale_date
        WHERE d.branch_id = 'BR02'""").fetchone()
    assert lebaran < rest * 0.7  # campus empties during the Lebaran exodus


def test_latent_demand_is_isolated_from_observable_tables(db):
    def columns(table: str) -> set[str]:
        return {
            r[0]
            for r in db.execute(
                f"SELECT column_name FROM information_schema.columns WHERE table_name = '{table}'"
            ).fetchall()
        }

    forbidden = {
        "latent_demand_qty",
        "expected_demand",
        "lost_sales_qty",
        "base_daily_demand",
        "dispersion",
        "traffic_scale",
        "annual_growth",
    }
    for table in ("daily_sales", "skus", "branches", "inventory_snapshots", "calendar_days"):
        assert not (columns(table) & forbidden), table
    assert {"latent_demand_qty", "lost_sales_qty"} <= columns("sim_diagnostics")


def test_inventory_snapshots_continue_from_last_day(db):
    mismatches = _scalar(
        db,
        f"""
        SELECT COUNT(*) FROM inventory_snapshots i
        JOIN daily_sales d ON d.branch_id = i.branch_id AND d.sku_id = i.sku_id
         AND d.sale_date = DATE '{HISTORY_END}'
        WHERE d.closing_stock_qty <> i.on_hand_qty""",
    )
    assert mismatches == 0
    assert _scalar(db, "SELECT COUNT(*) FROM inventory_snapshots WHERE version <> 1") == 0
    bad_expiry = _scalar(
        db,
        f"""
        SELECT COUNT(*) FROM inventory_snapshots i JOIN skus s USING (sku_id)
        WHERE (NOT s.is_perishable AND (i.earliest_expiry_date IS NOT NULL
                                        OR i.expiring_soon_qty <> 0))
           OR (s.is_perishable AND i.on_hand_qty > 0
               AND (i.earliest_expiry_date IS NULL
                    OR i.earliest_expiry_date < DATE '{BUSINESS_AS_OF}'))
           OR i.expiring_soon_qty > i.on_hand_qty""",
    )
    assert bad_expiry == 0
    assert _scalar(db, "SELECT SUM(expiring_soon_qty) FROM inventory_snapshots") > 0


def test_demo_users_are_labelled_and_hashed(db):
    users = db.execute(
        "SELECT username, role, branch_id, is_demo, password_hash FROM users ORDER BY user_id"
    ).fetchall()
    assert len(users) == 6 and all(u[3] for u in users)
    staff = [u for u in users if u[1] == "branch_staff"]
    managers = [u for u in users if u[1] == "area_manager"]
    assert len(staff) == 5 and {u[2] for u in staff} == {b.branch_id for b in catalog.BRANCHES}
    assert len(managers) == 1 and managers[0][2] is None
    assert users[0][0] == "staff.central"  # user_id 1, as in API_CONTRACT.md
    for user in users:
        assert user[4].startswith("scrypt$")
        assert verify_password(TEST_DEMO_PASSWORD, user[4])
        assert not verify_password("wrong-password", user[4])


def test_provenance_declares_simulated_data(db):
    row = db.execute(
        "SELECT is_simulated, random_seed, history_start_date, history_end_date, "
        "business_as_of_date, n_branches, n_skus, currency, disclaimer "
        "FROM data_provenance"
    ).fetchone()
    assert row[:8] == (True, RANDOM_SEED, HISTORY_START, HISTORY_END, BUSINESS_AS_OF, 5, 50, "IDR")
    assert "Simulated" in row[8] and "fictional" in row[8]


@pytest.mark.slow
def test_build_is_deterministic_and_seed_sensitive(tmp_path, seeded_db_path):
    again = tmp_path / "again.duckdb"
    build_database(again, demo_password="another-password")
    assert _fingerprint(again) == _fingerprint(seeded_db_path)
    other_seed = tmp_path / "other.duckdb"
    build_database(other_seed, seed=RANDOM_SEED + 1, demo_password="x-password")
    assert _fingerprint(other_seed)[0] != _fingerprint(seeded_db_path)[0]


@pytest.mark.slow
def test_rebuild_is_idempotent_and_if_missing_skips(tmp_path):
    path = tmp_path / "idempotent.duckdb"
    assert not is_already_seeded(path)
    build_database(path, demo_password="pw-one")
    build_database(path, demo_password="pw-two")  # full rebuild in place
    with duckdb.connect(str(path), read_only=True) as con:
        assert con.execute("SELECT COUNT(*) FROM daily_sales").fetchone()[0] == 182_500
        assert con.execute("SELECT COUNT(*) FROM users").fetchone()[0] == 6
    assert is_already_seeded(path)
    assert not is_already_seeded(path, seed=RANDOM_SEED + 1)
    modified = path.stat().st_mtime_ns
    assert data_pipeline.main(["--db", str(path), "--if-missing"]) == 0
    assert path.stat().st_mtime_ns == modified  # skipped, untouched
    assert not path.with_name(path.name + ".building").exists()


@pytest.mark.slow
def test_failed_build_keeps_previous_database(tmp_path, monkeypatch):
    path = tmp_path / "keep.duckdb"
    build_database(path, demo_password="pw")
    before = _fingerprint(path)
    original_insert = data_pipeline._insert_frame

    def failing_insert(con, table, frame):
        if table == "daily_sales":
            raise RuntimeError("simulated disk failure")
        original_insert(con, table, frame)

    monkeypatch.setattr(data_pipeline, "_insert_frame", failing_insert)
    with pytest.raises(RuntimeError, match="simulated disk failure"):
        build_database(path, demo_password="pw")
    assert _fingerprint(path) == before
    assert not path.with_name(path.name + ".building").exists()


def test_corrupt_existing_file_is_rebuilt_not_trusted(tmp_path, caplog):
    path = tmp_path / "corrupt.duckdb"
    path.write_bytes(b"this is not a duckdb file")
    assert not is_already_seeded(path)
    assert "will be rebuilt" in caplog.text


def test_password_hashing_contract():
    encoded = hash_password("s3cret-demo", salt=b"0123456789abcdef")
    assert encoded == hash_password("s3cret-demo", salt=b"0123456789abcdef")
    assert encoded.split("$")[:4] == ["scrypt", "16384", "8", "1"]
    assert verify_password("s3cret-demo", encoded)
    assert not verify_password("s3cret-demo!", encoded)
    assert hash_password("s3cret-demo") != hash_password("s3cret-demo")  # random salt
    with pytest.raises(ValueError):
        hash_password("")
    with pytest.raises(ValueError):
        verify_password("x", "bcrypt$not-supported")
    with pytest.raises(ValueError):
        verify_password("x", "scrypt$16384$8$1$!!notbase64!!$AAAA")
