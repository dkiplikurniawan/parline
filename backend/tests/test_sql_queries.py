"""Tests for the analytical SQL (sql_queries.sql + the v_daily_inventory_metrics view)."""

from __future__ import annotations

import math
import statistics
import subprocess
import sys
from datetime import date, timedelta
from pathlib import Path

import duckdb
import pandas as pd
import pytest

from data.paths import BACKEND_DIR, SCHEMA_PATH
from data.sql_runner import load_queries, parse_queries, referenced_parameters, run_query

EXPECTED_QUERIES = {
    "abc_xyz_segmentation",
    "branch_stockout_lost_sales",
    "lost_sales_estimate_validation",
    "perishable_waste_by_sku",
    "waste_cost_monthly_running",
    "demand_anomalies",
    "forecast_accuracy",
    "operations_kpis",
}
WINDOW_28 = {"start_date": date(2026, 11, 3), "end_date": date(2026, 11, 30)}


@pytest.fixture()
def tiny_db():
    """Empty schema with one branch and one SKU, for exact hand-computed checks."""
    con = duckdb.connect()
    con.execute(SCHEMA_PATH.read_text(encoding="utf-8"))
    con.execute(
        "INSERT INTO branches VALUES ('BR01', 'Test Branch', 'AREA-1', 'office', "
        "'Fictional', DATE '2024-01-01', TRUE)"
    )
    con.execute(
        "INSERT INTO skus VALUES ('SKU001', 'Test Croissant', 'bakery', TRUE, 2, 'pcs', "
        "9000, 18000, 6, 1, '2000000000015', TRUE)"
    )
    yield con
    con.close()


def _insert_day(con, day: date, sold: int, stockout: bool) -> None:
    received = sold if stockout else sold + 3
    closing = 0 if stockout else 3
    con.execute(
        "INSERT INTO daily_sales VALUES (?, 'BR01', 'SKU001', 0, ?, ?, 0, ?, ?, FALSE, FALSE)",
        [day, received, sold, closing, stockout],
    )


def test_all_named_queries_load_and_use_known_parameters():
    queries = load_queries()
    assert set(queries) == EXPECTED_QUERIES
    allowed = {"start_date", "end_date", "branch_id", "run_id"}
    for name, sql in queries.items():
        assert referenced_parameters(sql) <= allowed, name


def test_parse_queries_rejects_bad_files():
    with pytest.raises(ValueError, match="duplicate"):
        parse_queries("-- name: a\nSELECT 1;\n-- name: a\nSELECT 2;")
    with pytest.raises(ValueError, match="no SQL body"):
        parse_queries("-- name: empty\n\n-- name: b\nSELECT 1;")
    with pytest.raises(ValueError, match="no '-- name:' markers"):
        parse_queries("SELECT 1;")


def test_run_query_reports_unknown_names(db):
    with pytest.raises(KeyError, match="available: abc_xyz_segmentation"):
        run_query(db, "does_not_exist")


def test_every_query_runs_on_the_seeded_database(db):
    for name in EXPECTED_QUERIES:
        frame = run_query(db, name)
        assert isinstance(frame, pd.DataFrame)
        if name != "forecast_accuracy":  # needs backtest forecasts (Milestone 3)
            assert len(frame) > 0, name


def test_abc_xyz_segmentation(db):
    frame = run_query(db, "abc_xyz_segmentation")
    assert len(frame) == 50
    assert frame.revenue_share.sum() == pytest.approx(1.0, abs=1e-4)
    assert frame.cumulative_share.is_monotonic_increasing
    assert frame.cumulative_share.iloc[-1] == pytest.approx(1.0, abs=1e-4)
    a_items = frame[frame.abc_class == "A"]
    assert a_items.revenue_share.sum() >= 0.80
    assert (a_items.cumulative_share - a_items.revenue_share).max() < 0.80
    assert set(frame.abc_class) == {"A", "B", "C"}
    for _, row in frame.iterrows():
        expected = "X" if row.cv_weekly <= 0.5 else ("Y" if row.cv_weekly <= 1.0 else "Z")
        assert row.xyz_class == expected
    assert frame.iloc[0].revenue_rank == 1 and frame.iloc[0].revenue_idr == frame.revenue_idr.max()


def test_branch_stockout_rates_match_raw_data(db):
    frame = run_query(db, "branch_stockout_lost_sales", WINDOW_28)
    raw = (
        db.execute("""
        SELECT branch_id, 100.0 * AVG(stockout_flag::INT) AS rate, COUNT(*) AS n
        FROM daily_sales WHERE sale_date BETWEEN DATE '2026-11-03' AND DATE '2026-11-30'
        GROUP BY branch_id""")
        .df()
        .set_index("branch_id")
    )
    assert len(frame) == 5
    for _, row in frame.iterrows():
        assert row.sku_days == raw.loc[row.branch_id, "n"] == 28 * 50
        assert row.stockout_rate_pct == pytest.approx(raw.loc[row.branch_id, "rate"], abs=1e-3)
        assert row.est_lost_units >= 0 and row.est_lost_sales_idr >= row.est_lost_margin_idr >= 0
        assert row.stockout_episodes <= row.stockout_days
    assert frame.est_lost_sales_idr.is_monotonic_decreasing
    filtered = run_query(db, "branch_stockout_lost_sales", {**WINDOW_28, "branch_id": "BR03"})
    assert list(filtered.branch_id) == ["BR03"]


def test_lost_sales_estimate_only_on_stockout_days(db):
    assert (
        db.execute(
            "SELECT COUNT(*) FROM v_daily_inventory_metrics "
            "WHERE NOT stockout_flag AND est_lost_units <> 0"
        ).fetchone()[0]
        == 0
    )
    assert (
        db.execute("SELECT MIN(est_lost_units) FROM v_daily_inventory_metrics").fetchone()[0] >= 0
    )


def test_lost_sales_estimate_is_validated_against_simulated_truth(db):
    """Diagnostic: the observable estimate must be informative but is allowed to be conservative."""
    frame = run_query(db, "lost_sales_estimate_validation")
    total = frame[frame.branch_id.isna()].iloc[0]
    assert 0.4 <= total.estimate_to_truth_ratio <= 1.2
    per_branch = frame.dropna(subset=["branch_id"])
    non_perishable = per_branch[~per_branch.is_perishable.astype(bool)]
    ratio = non_perishable.est_lost_units.sum() / non_perishable.true_lost_units.sum()
    assert 0.7 <= ratio <= 1.3


def test_inverse_mills_lost_sales_matches_closed_form(tiny_db):
    """The SQL erfc approximation must agree with the exact normal conditional expectation."""
    start = date(2026, 1, 5)
    sales = [
        10,
        12,
        9,
        14,
        11,
        8,
        13,
        10,
        15,
        9,
        12,
        11,
        10,
        14,
        9,
        13,
        12,
        8,
        11,
        10,
        15,
        12,
        9,
        13,
        11,
        10,
        14,
        12,
        9,
    ]
    for offset, sold in enumerate(sales):
        _insert_day(tiny_db, start + timedelta(days=offset), sold, stockout=False)
    cases = {len(sales): 16, len(sales) + 1: 7}  # z > 0 and z < 0 branches
    for offset, sold in cases.items():
        _insert_day(tiny_db, start + timedelta(days=offset), sold, stockout=True)
    observed = sales + [cases[len(sales)], cases[len(sales) + 1]]

    for offset, cut in cases.items():
        same_weekday = [observed[i] for i in range(offset - 28, offset, 7)][-4:]
        mean = statistics.fmean(same_weekday)
        sd = statistics.stdev(observed[offset - 28 : offset])
        z = (cut - mean) / sd
        mills = (math.exp(-0.5 * z * z) / math.sqrt(2 * math.pi)) / (
            0.5 * math.erfc(z / math.sqrt(2))
        )
        expected = max(mean + sd * mills - cut, 0.0)
        got = tiny_db.execute(
            "SELECT est_lost_units FROM v_daily_inventory_metrics WHERE sale_date = ?",
            [start + timedelta(days=offset)],
        ).fetchone()[0]
        assert got == pytest.approx(expected, abs=1e-4), (offset, z)
        assert got > 0


def test_perishable_waste_by_sku(db):
    frame = run_query(db, "perishable_waste_by_sku", WINDOW_28)
    perishable = {
        r[0] for r in db.execute("SELECT sku_id FROM skus WHERE is_perishable").fetchall()
    }
    assert set(frame.sku_id) <= perishable and len(frame) == 5 * 25
    costs = dict(db.execute("SELECT sku_id, unit_cost FROM skus").fetchall())
    assert (frame.waste_cost_idr == frame.waste_units * frame.sku_id.map(costs)).all()
    assert frame.waste_rate_pct.between(0, 100).all()
    assert sorted(frame.waste_quartile.unique()) == [1, 2, 3, 4]
    worst, best = frame[frame.waste_quartile == 1], frame[frame.waste_quartile == 4]
    assert worst.waste_rate_pct.min() >= best.waste_rate_pct.max()
    assert (frame.expiry_risk_idr >= 0).all()


def test_waste_monthly_running_totals(db):
    frame = run_query(db, "waste_cost_monthly_running")
    for _, group in frame.groupby("branch_id"):
        assert group.running_waste_cost_idr.is_monotonic_increasing
        assert group.running_waste_cost_idr.iloc[-1] == group.waste_cost_idr.sum()
        diffs = group.waste_cost_idr.diff().iloc[1:].astype("int64").tolist()
        assert group.mom_change_idr.iloc[1:].astype("int64").tolist() == diffs


def test_demand_anomalies_find_injected_spikes(db):
    """Validated against simulator truth (test-only use of sim_diagnostics)."""
    start = date(2025, 1, 5)
    flagged = run_query(db, "demand_anomalies", {"start_date": start})
    spikes = flagged[flagged.anomaly_type == "spike"]
    assert (spikes.z_score >= 3.5).all()
    truth = db.execute(
        """
        SELECT d.sale_date, d.branch_id, d.sku_id,
               (g.latent_demand_qty >= 2.5 * g.expected_demand
                AND g.latent_demand_qty - g.expected_demand >= 4) AS is_spike
        FROM daily_sales d JOIN sim_diagnostics g USING (sale_date, branch_id, sku_id)
        WHERE NOT d.stockout_flag AND d.sale_date >= ?""",
        [start],
    ).df()
    merged = truth.merge(
        spikes[["sale_date", "branch_id", "sku_id"]].assign(flag=True),
        on=["sale_date", "branch_id", "sku_id"],
        how="left",
    )
    merged["flag"] = merged["flag"].fillna(False).astype(bool)
    true_positives = (merged.flag & merged.is_spike).sum()
    assert true_positives / merged.flag.sum() >= 0.6  # precision: few false alarms
    assert true_positives / merged.is_spike.sum() >= 0.25  # recall
    assert len(spikes) / len(truth) < 0.01


def test_forecast_accuracy_on_hand_computed_values(tiny_db):
    days = [date(2026, 11, 1) + timedelta(days=i) for i in range(4)]
    actuals = [10, 20, 5, 7]
    for day, sold in zip(days, actuals, strict=True):
        _insert_day(tiny_db, day, sold, stockout=(day == days[3]))  # last day censored
    tiny_db.execute(
        "INSERT INTO forecast_runs (run_id, run_kind, train_end_date) VALUES "
        "('bt-1', 'backtest', DATE '2026-10-31'), "
        "('prod-1', 'production', DATE '2026-10-31')"
    )
    rows = [  # (run, target, horizon, p10, p50, p90)
        ("bt-1", days[0], 1, 6.0, 12.0, 15.0),
        ("bt-1", days[1], 2, 8.0, 14.0, 18.0),
        ("bt-1", days[2], 3, 6.0, 8.0, 9.0),
        ("bt-1", days[3], 4, 1.0, 2.0, 3.0),
        ("prod-1", days[0], 1, 0.0, 99.0, 99.0),
    ]
    for run, target, horizon, p10, p50, p90 in rows:
        tiny_db.execute(
            "INSERT INTO forecasts (run_id, model_name, branch_id, sku_id, "
            "origin_date, target_date, horizon_day, p10, p50, p90) VALUES "
            "(?, 'lgbm_conformal', 'BR01', 'SKU001', DATE '2026-10-31', ?, ?, ?, ?, ?)",
            [run, target, horizon, p10, p50, p90],
        )
    frame = run_query(tiny_db, "forecast_accuracy", {"run_id": None})
    overall = frame[frame.dimension == "overall"].iloc[0]
    assert overall.n_obs == 3  # censored day and production run excluded
    assert overall.wape_pct == pytest.approx(100 * (2 + 6 + 3) / 35, abs=1e-3)
    assert overall.bias_pct == pytest.approx(100 * (34 - 35) / 35, abs=1e-3)
    pinball = (0.1 * 5 + 0.9 * 2 + 0.1 * 4) / 3  # y<q: (1-tau)(q-y); y>q: tau(y-q)
    assert overall.pinball_p90 == pytest.approx(pinball, abs=1e-4)
    assert overall.coverage_p90_pct == pytest.approx(100 * 2 / 3, abs=1e-3)
    assert overall.interval_coverage_p10_p90_pct == pytest.approx(100 * 1 / 3, abs=1e-3)
    assert set(frame.dimension) == {"overall", "branch", "category", "horizon"}
    assert sorted(frame[frame.dimension == "horizon"].dimension_value) == ["1", "2", "3"]


def test_operations_kpis_rollup(db):
    frame = run_query(db, "operations_kpis", WINDOW_28)
    branches, total = frame[~frame.is_total], frame[frame.is_total].iloc[0]
    assert len(branches) == 5 and total.branch_id == "ALL"
    assert total.sku_days == 28 * 250
    for column in ("revenue_idr", "est_lost_sales_idr", "waste_cost_idr"):
        assert total[column] == pytest.approx(branches[column].sum(), abs=5)
    assert 0 < total.stockout_rate_pct < 100 and 0 < total.waste_rate_pct < 100


def test_cli_lists_and_exports(seeded_db_path, tmp_path):
    def run(*args: str) -> subprocess.CompletedProcess:
        return subprocess.run(
            [sys.executable, "-m", "data.sql_runner", *args],
            cwd=BACKEND_DIR,
            capture_output=True,
            text=True,
            check=False,
        )

    listed = run("--list")
    assert listed.returncode == 0 and set(listed.stdout.split()) == EXPECTED_QUERIES
    out = tmp_path / "abc.csv"
    exported = run("abc_xyz_segmentation", "--db", str(seeded_db_path), "--csv", str(out))
    assert exported.returncode == 0, exported.stderr
    assert len(pd.read_csv(out)) == 50
    missing = run("operations_kpis", "--db", str(Path(tmp_path) / "missing.duckdb"))
    assert missing.returncode == 2 and "database not found" in missing.stderr
