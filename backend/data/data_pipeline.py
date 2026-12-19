"""Deterministic 24-month retail simulator and DuckDB seeder for ParLine.

Usage (from ``backend/``)::

    python -m data.data_pipeline                # rebuild parline.duckdb from scratch
    python -m data.data_pipeline --if-missing   # skip when an identical dataset already exists

Everything written here is SIMULATED data for a fictional chain (5 branches x 50 SKUs, IDR).
The simulation separates what a real business could observe from what only a simulator
knows:

* ``daily_sales`` holds observable facts: stock flow, POS sales censored at available stock,
  expiry waste and calendar flags.
* ``sim_diagnostics`` holds latent (uncensored) demand. It exists for validation only and is
  never used as a forecasting feature.

Determinism: every branch x SKU series draws from its own generator seeded with
``[seed, branch_index, sku_index]``, so results don't depend on loop order. The database
is built in a temporary file and swapped in atomically, so re-running never duplicates rows
or leaves a half-built database behind.
"""

from __future__ import annotations

import argparse
import logging
import math
import os
import time
from dataclasses import dataclass
from datetime import UTC, date, datetime, timedelta
from pathlib import Path

import duckdb
import numpy as np
import pandas as pd

from data import catalog
from data.catalog import Branch, Sku
from data.passwords import hash_password
from data.paths import SCHEMA_PATH, default_db_path, load_local_env

LOG = logging.getLogger("parline.pipeline")

# ---------------------------------------------------------------------------
# Dataset identity and time window
# ---------------------------------------------------------------------------
DATASET_ID = "parline-sim-v1"
GENERATOR = "backend/data/data_pipeline.py"
GENERATOR_VERSION = "1.0.0"
RANDOM_SEED = 20241201
HISTORY_START = date(2024, 12, 1)
HISTORY_END = date(2026, 11, 30)  # 730 days inclusive
BUSINESS_AS_OF = HISTORY_END + timedelta(days=1)
CALENDAR_END = BUSINESS_AS_OF + timedelta(days=60)
BURN_IN_DAYS = 35  # simulated before HISTORY_START so ordering heuristics have history
DISCLAIMER = "Simulated demo data for a fictional retail chain. Not real business results."
EXPECTED_HISTORY_DAYS = (HISTORY_END - HISTORY_START).days + 1

DEMO_PASSWORD_ENV_VAR = "DEMO_USER_PASSWORD"
# Public credential for clearly labelled demo accounts on simulated data. Documented in the
# README and .env.example. Set DEMO_USER_PASSWORD to override it.
PUBLIC_DEMO_PASSWORD = "parline-demo"
SNAPSHOT_UPDATED_AT = datetime(2026, 11, 30, 15, 0, 0)  # 22:00 Asia/Jakarta close, as UTC
EXPIRING_SOON_DAYS = 2  # "expires within 48 h": sellable today or tomorrow only

# ---------------------------------------------------------------------------
# Demand model (simulator-only parameters)
# ---------------------------------------------------------------------------
_DOW_RAW: dict[str, tuple[float, ...]] = {  # Monday .. Sunday
    "office": (1.12, 1.10, 1.10, 1.10, 1.08, 0.80, 0.70),
    "campus": (1.12, 1.12, 1.10, 1.08, 0.98, 0.80, 0.80),
    "transit": (1.15, 1.10, 1.08, 1.10, 1.15, 0.75, 0.67),
    "mall": (0.85, 0.85, 0.88, 0.90, 1.05, 1.25, 1.22),
    "residential": (0.95, 0.93, 0.93, 0.95, 1.02, 1.12, 1.10),
}
DOW_PROFILE = {fmt: np.array(v) / np.mean(v) for fmt, v in _DOW_RAW.items()}

FORMAT_AFFINITY: dict[str, dict[str, float]] = {
    "office": {
        "ready_meals": 1.30,
        "bakery": 1.10,
        "beverages": 1.10,
        "pantry": 0.80,
        "household": 0.70,
    },
    "campus": {
        "snacks": 1.30,
        "beverages": 1.20,
        "ready_meals": 1.10,
        "pantry": 0.70,
        "household": 0.80,
    },
    "transit": {
        "bakery": 1.20,
        "beverages": 1.30,
        "chilled_dairy": 1.20,
        "pantry": 0.60,
        "household": 0.80,
    },
    "mall": {"bakery": 1.10, "chilled_dairy": 1.10, "pantry": 1.20, "snacks": 1.10},
    "residential": {"pantry": 1.40, "household": 1.50, "chilled_dairy": 1.10, "ready_meals": 0.80},
}
PAYDAY_UPLIFT = {
    "bakery": 0.10,
    "ready_meals": 0.18,
    "chilled_dairy": 0.10,
    "beverages": 0.06,
    "snacks": 0.14,
    "pantry": 0.22,
    "household": 0.12,
}
RAMADAN_BY_CATEGORY = {
    "bakery": 1.10,
    "snacks": 1.15,
    "ready_meals": 0.80,
    "chilled_dairy": 0.90,
    "beverages": 0.95,
    "pantry": 1.10,
}
RAMADAN_BY_FORMAT = {"office": 0.90}
PRE_LEBARAN_BY_CATEGORY = {
    "pantry": 1.35,
    "snacks": 1.30,
    "household": 1.20,
    "bakery": 1.15,
    "beverages": 1.10,
}
PRE_LEBARAN_BY_FORMAT = {"transit": 1.15}
LEBARAN_WEEK_BY_FORMAT = {
    "office": 0.45,
    "campus": 0.40,
    "transit": 0.70,
    "mall": 0.90,
    "residential": 0.65,
}
HOLIDAY_BY_FORMAT = {
    "office": 0.50,
    "campus": 0.60,
    "transit": 0.75,
    "mall": 1.25,
    "residential": 1.10,
}
INDEPENDENCE_DAY_UPLIFT = {"snacks": 1.15, "beverages": 1.15}
YEAR_END_BY_FORMAT = {"mall": 1.25, "residential": 1.10, "office": 0.85}
LATE_DECEMBER_OFFICE = 0.70  # 22-31 December
YEAR_END_BAKERY = 1.15
SCHOOL_BREAK_CAMPUS = 0.55

# Product events that a forecaster has to adapt to (step changes in demand level).
STEP_CHANGES: dict[str, tuple[date, float]] = {
    "SKU021": (date(2026, 3, 1), 1.35),  # iced palm sugar coffee becomes a local favourite
    "SKU006": (date(2025, 10, 1), 0.70),  # garlic cheese bread recipe change
}
# Supplier outages: no non-perishable orders can be placed in these windows.
SUPPLY_DISRUPTIONS: dict[str, tuple[tuple[date, date], ...]] = {
    "SKU031": ((date(2025, 8, 4), date(2025, 8, 24)),),
    "SKU040": ((date(2026, 5, 11), date(2026, 5, 24)),),
}
SPIKE_PROBABILITY = 0.003  # bulk / catering orders
SPIKE_MULTIPLIER = (2.5, 4.0)
PAIR_NOISE_SIGMA = 0.22  # branch x SKU popularity
SKU_GROWTH_RANGE = (-0.08, 0.15)  # yearly trend per SKU

# ---------------------------------------------------------------------------
# Replenishment heuristic (deliberately imperfect, so stockouts AND waste both happen)
# ---------------------------------------------------------------------------
PERISHABLE_BUFFER = (1.15, 1.60)
NON_PERISHABLE_BUFFER = (0.95, 1.35)
STOCKOUT_REACTION = 1.30  # staff order more after selling out
LONG_LIFE_PERISHABLE_DAYS = 4  # perishables lasting this long are stocked for 2 days of sales
DELIVERY_FAIL_P = 0.01  # central kitchen misses a delivery
DELIVERY_SHORT_P = 0.03  # central kitchen delivers half
SUPPLIER_DELAY_P = 0.05  # distributor arrives two days late
SUPPLIER_SHORT_P = 0.03  # distributor delivers 60 %
REVIEW_PERIOD_DAYS = 7
SAFETY_DAYS = 3


@dataclass(frozen=True)
class SeriesOutput:
    opening: np.ndarray
    received: np.ndarray
    sales: np.ndarray
    waste: np.ndarray
    closing: np.ndarray
    stockout: np.ndarray
    expected_demand: np.ndarray
    latent_demand: np.ndarray
    on_hand: int
    on_order: int
    earliest_expiry: date | None
    expiring_soon: int


@dataclass(frozen=True)
class SimulationResult:
    calendar: pd.DataFrame
    daily_sales: pd.DataFrame
    sim_diagnostics: pd.DataFrame
    inventory_snapshots: pd.DataFrame


@dataclass(frozen=True)
class BuildSummary:
    db_path: Path
    seed: int
    daily_sales_rows: int
    stockout_rate_pct: float
    perishable_waste_rate_pct: float
    elapsed_seconds: float


def simulation_dates(start: date = HISTORY_START, end: date = HISTORY_END) -> list[date]:
    """All simulated dates, burn-in included."""
    first = start - timedelta(days=BURN_IN_DAYS)
    return [first + timedelta(days=offset) for offset in range((end - first).days + 1)]


def calendar_multiplier(day: date, store_format: str, category: str) -> float:
    """Combined day-of-week, payday, holiday and seasonal effect for one date."""
    multiplier = float(DOW_PROFILE[store_format][day.isoweekday() - 1])
    if catalog.is_payday_window(day):
        multiplier *= 1.0 + PAYDAY_UPLIFT[category]
    label = catalog.season_label(day)
    if label == "lebaran_week":
        multiplier *= LEBARAN_WEEK_BY_FORMAT[store_format]
    elif day in catalog.PUBLIC_HOLIDAYS:
        multiplier *= HOLIDAY_BY_FORMAT[store_format]
        if day.month == 8 and day.day == 17:
            multiplier *= INDEPENDENCE_DAY_UPLIFT.get(category, 1.0)
    if label == "pre_lebaran":
        multiplier *= PRE_LEBARAN_BY_CATEGORY.get(category, 1.0)
        multiplier *= PRE_LEBARAN_BY_FORMAT.get(store_format, 1.0)
    elif label == "ramadan":
        multiplier *= RAMADAN_BY_CATEGORY.get(category, 1.0)
        multiplier *= RAMADAN_BY_FORMAT.get(store_format, 1.0)
    if day.month == 12 and day.day >= 15:
        if store_format == "office" and day.day >= 22:
            multiplier *= LATE_DECEMBER_OFFICE
        else:
            multiplier *= YEAR_END_BY_FORMAT.get(store_format, 1.0)
        if category == "bakery":
            multiplier *= YEAR_END_BAKERY
    if store_format == "campus" and catalog.is_school_break(day):
        multiplier *= SCHOOL_BREAK_CAMPUS
    return multiplier


def expected_demand(
    sku: Sku,
    branch: Branch,
    dates: list[date],
    pair_noise: float,
    sku_growth: float,
    calendar_effect: np.ndarray,
) -> np.ndarray:
    """Latent mean demand per day for one branch x SKU series (no spikes)."""
    years = np.array([(d - HISTORY_START).days / 365.25 for d in dates])
    trend = (1.0 + sku_growth) ** years * (1.0 + branch.annual_growth) ** years
    affinity = FORMAT_AFFINITY[branch.store_format].get(sku.category, 1.0)
    mu = (
        sku.base_daily_demand
        * branch.traffic_scale
        * affinity
        * pair_noise
        * calendar_effect
        * trend
    )
    step = STEP_CHANGES.get(sku.sku_id)
    if step is not None:
        start, factor = step
        mu = np.where(np.array([d >= start for d in dates]), mu * factor, mu)
    return mu


def _round_up_to_moq(quantity: int, moq: int) -> int:
    return 0 if quantity <= 0 else -(-quantity // moq) * moq


def _is_disrupted(sku_id: str, day: date) -> bool:
    return any(start <= day <= end for start, end in SUPPLY_DISRUPTIONS.get(sku_id, ()))


def simulate_series(
    sku: Sku,
    branch: Branch,
    dates: list[date],
    mu: np.ndarray,
    rng: np.random.Generator,
) -> SeriesOutput:
    """Simulate demand, censored sales, FIFO expiry and replenishment for one series."""
    n = len(dates)
    spikes = rng.random(n) < SPIKE_PROBABILITY
    spike_factor = np.where(spikes, rng.uniform(*SPIKE_MULTIPLIER, n), 1.0)
    size = sku.dispersion
    draw_mean = mu * spike_factor
    demand = rng.negative_binomial(size, size / (size + draw_mean))
    delivery_draw = rng.random(n)
    buffer_range = PERISHABLE_BUFFER if sku.is_perishable else NON_PERISHABLE_BUFFER
    order_buffer = float(rng.uniform(*buffer_range))

    shelf, lead, moq = sku.shelf_life_days, sku.lead_time_days, sku.min_order_qty
    lots: list[list[int]] = []  # [expiry_index, quantity], ascending expiry (FIFO)
    arrivals: dict[int, int] = {}
    initial = math.ceil(mu[0] * (1.2 if sku.is_perishable else 14.0))
    if initial > 0:
        lots.append([shelf - 1, initial])

    opening = np.zeros(n, dtype=np.int64)
    received = np.zeros(n, dtype=np.int64)
    sales = np.zeros(n, dtype=np.int64)
    waste = np.zeros(n, dtype=np.int64)
    closing = np.zeros(n, dtype=np.int64)
    stockout = np.zeros(n, dtype=bool)

    for i in range(n):
        open_qty = sum(qty for _, qty in lots)
        arriving = arrivals.pop(i, 0)
        if arriving > 0:
            lots.append([i + shelf - 1, arriving])
        available = open_qty + arriving
        sold = min(int(demand[i]), available)
        remaining = sold
        for lot in lots:  # oldest stock leaves the shelf first
            if remaining == 0:
                break
            take = min(lot[1], remaining)
            lot[1] -= take
            remaining -= take
        expired = sum(qty for expiry, qty in lots if expiry <= i)
        lots = [lot for lot in lots if lot[1] > 0 and lot[0] > i]
        end_qty = available - sold - expired

        opening[i], received[i], sales[i] = open_qty, arriving, sold
        waste[i], closing[i] = expired, end_qty
        stockout[i] = sold == available

        if sku.is_perishable:
            if i + 1 < n:
                if i >= 7:  # same weekday last week blended with the weekly mean
                    estimate = 0.5 * sales[i - 6] + 0.5 * sales[i - 6 : i + 1].mean()
                else:
                    estimate = float(mu[i + 1])
                if stockout[i]:
                    estimate *= STOCKOUT_REACTION
                cover_days = 2 if shelf >= LONG_LIFE_PERISHABLE_DAYS else 1
                target = math.ceil(estimate * cover_days * order_buffer)
                order = _round_up_to_moq(target - end_qty, moq)
                if order > 0:
                    draw = delivery_draw[i]
                    if draw < DELIVERY_FAIL_P:
                        order = 0
                    elif draw < DELIVERY_FAIL_P + DELIVERY_SHORT_P:
                        order = math.ceil(order * 0.5)
                    if order > 0:
                        arrivals[i + 1] = arrivals.get(i + 1, 0) + order
        elif dates[i].isoweekday() == branch.review_weekday and not _is_disrupted(
            sku.sku_id, dates[i]
        ):
            recent = sales[max(0, i - 27) : i + 1].mean() if i >= 7 else float(mu[i])
            order_up_to = math.ceil(
                recent * (lead + REVIEW_PERIOD_DAYS + SAFETY_DAYS) * order_buffer
            )
            position = end_qty + sum(arrivals.values())
            order = _round_up_to_moq(order_up_to - position, moq)
            if order > 0:
                draw = delivery_draw[i]
                delay = 2 if draw < SUPPLIER_DELAY_P else 0
                if SUPPLIER_DELAY_P <= draw < SUPPLIER_DELAY_P + SUPPLIER_SHORT_P:
                    order = math.ceil(order * 0.6)
                arrivals[i + lead + delay] = arrivals.get(i + lead + delay, 0) + order

    as_of_index = n  # BUSINESS_AS_OF is the day after the last simulated date
    if sku.is_perishable and lots:
        earliest = dates[0] + timedelta(days=min(expiry for expiry, _ in lots))
        expiring = sum(qty for expiry, qty in lots if expiry < as_of_index + EXPIRING_SOON_DAYS)
    else:
        earliest, expiring = None, 0
    return SeriesOutput(
        opening=opening,
        received=received,
        sales=sales,
        waste=waste,
        closing=closing,
        stockout=stockout,
        expected_demand=mu,
        latent_demand=demand.astype(np.int64),
        on_hand=int(closing[-1]),
        on_order=int(sum(arrivals.values())),
        earliest_expiry=earliest,
        expiring_soon=int(expiring),
    )


def simulate(seed: int = RANDOM_SEED) -> SimulationResult:
    """Run the full simulation and return database-ready frames."""
    dates = simulation_dates()
    recorded = dates[BURN_IN_DAYS:]
    if len(recorded) != EXPECTED_HISTORY_DAYS:
        raise RuntimeError(f"expected {EXPECTED_HISTORY_DAYS} history days, got {len(recorded)}")
    calendar_rows = catalog.build_calendar(HISTORY_START, CALENDAR_END)
    calendar = pd.DataFrame([row.__dict__ for row in calendar_rows])
    by_date = {row.cal_date: row for row in calendar_rows}
    is_payday = np.array([by_date[d].is_payday for d in recorded])
    is_holiday = np.array([by_date[d].is_holiday for d in recorded])

    effects: dict[tuple[str, str], np.ndarray] = {}
    sku_growth = {
        sku.sku_id: float(np.random.default_rng([seed, 7, s_idx]).uniform(*SKU_GROWTH_RANGE))
        for s_idx, sku in enumerate(catalog.SKUS)
    }
    columns: dict[str, list[np.ndarray]] = {
        key: []
        for key in (
            "branch_id",
            "sku_id",
            "opening",
            "received",
            "sales",
            "waste",
            "closing",
            "stockout",
            "expected",
            "latent",
        )
    }
    snapshots = []
    for b_idx, branch in enumerate(catalog.BRANCHES):
        for s_idx, sku in enumerate(catalog.SKUS):
            key = (branch.store_format, sku.category)
            if key not in effects:
                effects[key] = np.array(
                    [calendar_multiplier(d, branch.store_format, sku.category) for d in dates]
                )
            rng = np.random.default_rng([seed, 1, b_idx, s_idx])
            pair_noise = float(rng.lognormal(0.0, PAIR_NOISE_SIGMA))
            mu = expected_demand(
                sku, branch, dates, pair_noise, sku_growth[sku.sku_id], effects[key]
            )
            out = simulate_series(sku, branch, dates, mu, rng)
            window = slice(BURN_IN_DAYS, None)
            columns["branch_id"].append(np.full(len(recorded), branch.branch_id))
            columns["sku_id"].append(np.full(len(recorded), sku.sku_id))
            columns["opening"].append(out.opening[window])
            columns["received"].append(out.received[window])
            columns["sales"].append(out.sales[window])
            columns["waste"].append(out.waste[window])
            columns["closing"].append(out.closing[window])
            columns["stockout"].append(out.stockout[window])
            columns["expected"].append(np.round(out.expected_demand[window], 4))
            columns["latent"].append(out.latent_demand[window])
            snapshots.append(
                {
                    "branch_id": branch.branch_id,
                    "sku_id": sku.sku_id,
                    "on_hand_qty": out.on_hand,
                    "on_order_qty": out.on_order,
                    "earliest_expiry_date": out.earliest_expiry,
                    "expiring_soon_qty": out.expiring_soon,
                    "version": 1,
                    "source": "simulation",
                    "updated_at": SNAPSHOT_UPDATED_AT,
                    "updated_by": None,
                }
            )

    n_series = len(catalog.BRANCHES) * len(catalog.SKUS)
    sale_dates = pd.to_datetime(np.tile(np.array(recorded, dtype="datetime64[D]"), n_series))
    flat = {key: np.concatenate(parts) for key, parts in columns.items()}
    daily_sales = pd.DataFrame(
        {
            "sale_date": sale_dates,
            "branch_id": flat["branch_id"],
            "sku_id": flat["sku_id"],
            "opening_stock_qty": flat["opening"],
            "received_qty": flat["received"],
            "observed_sales_qty": flat["sales"],
            "waste_qty": flat["waste"],
            "closing_stock_qty": flat["closing"],
            "stockout_flag": flat["stockout"],
            "is_payday": np.tile(is_payday, n_series),
            "is_holiday": np.tile(is_holiday, n_series),
        }
    )
    sim_diagnostics = pd.DataFrame(
        {
            "sale_date": sale_dates,
            "branch_id": flat["branch_id"],
            "sku_id": flat["sku_id"],
            "expected_demand": flat["expected"],
            "latent_demand_qty": flat["latent"],
            "lost_sales_qty": flat["latent"] - flat["sales"],
        }
    )
    return SimulationResult(calendar, daily_sales, sim_diagnostics, pd.DataFrame(snapshots))


def _reference_frames(demo_password: str, seed: int) -> dict[str, pd.DataFrame]:
    provenance = pd.DataFrame(
        [
            {
                "dataset_id": DATASET_ID,
                "is_simulated": True,
                "generator": GENERATOR,
                "generator_version": GENERATOR_VERSION,
                "random_seed": seed,
                "history_start_date": HISTORY_START,
                "history_end_date": HISTORY_END,
                "business_as_of_date": BUSINESS_AS_OF,
                "n_branches": len(catalog.BRANCHES),
                "n_skus": len(catalog.SKUS),
                "currency": catalog.CURRENCY,
                "timezone": catalog.TIMEZONE,
                "disclaimer": DISCLAIMER,
                "generated_at": datetime.now(UTC).replace(tzinfo=None),
            }
        ]
    )
    branches = pd.DataFrame(
        [
            {
                "branch_id": b.branch_id,
                "name": b.name,
                "area_code": catalog.AREA_CODE,
                "store_format": b.store_format,
                "city_label": b.city_label,
                "opened_on": b.opened_on,
                "is_active": True,
            }
            for b in catalog.BRANCHES
        ]
    )
    users = [
        {
            "username": b.demo_username,
            "display_name": f"Demo Staff · {b.name}",
            "role": "branch_staff",
            "branch_id": b.branch_id,
            "area_code": catalog.AREA_CODE,
            "password_hash": hash_password(demo_password),
            "is_demo": True,
        }
        for b in catalog.BRANCHES
    ]
    users.append(
        {
            "username": catalog.MANAGER_USERNAME,
            "display_name": "Demo Area Manager",
            "role": "area_manager",
            "branch_id": None,
            "area_code": catalog.AREA_CODE,
            "password_hash": hash_password(demo_password),
            "is_demo": True,
        }
    )
    skus = pd.DataFrame(
        [
            {
                "sku_id": s.sku_id,
                "name": s.name,
                "category": s.category,
                "is_perishable": s.is_perishable,
                "shelf_life_days": s.shelf_life_days,
                "unit": s.unit,
                "unit_cost": s.unit_cost,
                "selling_price": s.selling_price,
                "min_order_qty": s.min_order_qty,
                "lead_time_days": s.lead_time_days,
                "barcode": s.barcode,
                "is_active": True,
            }
            for s in catalog.SKUS
        ]
    )
    return {
        "data_provenance": provenance,
        "branches": branches,
        "users": pd.DataFrame(users),
        "skus": skus,
    }


def _insert_frame(con: duckdb.DuckDBPyConnection, table: str, frame: pd.DataFrame) -> None:
    column_list = ", ".join(frame.columns)
    con.register("incoming_frame", frame)
    try:
        con.execute(f"INSERT INTO {table} ({column_list}) SELECT {column_list} FROM incoming_frame")
    finally:
        con.unregister("incoming_frame")


def _remove_database_files(path: Path) -> None:
    for candidate in (path, path.with_name(path.name + ".wal")):
        candidate.unlink(missing_ok=True)


def build_database(
    db_path: Path, *, seed: int = RANDOM_SEED, demo_password: str = PUBLIC_DEMO_PASSWORD
) -> BuildSummary:
    """Simulate and write a complete database to ``db_path``, replacing it atomically."""
    started = time.perf_counter()
    db_path = Path(db_path)
    db_path.parent.mkdir(parents=True, exist_ok=True)
    staging = db_path.with_name(db_path.name + ".building")
    _remove_database_files(staging)

    result = simulate(seed)
    reference = _reference_frames(demo_password, seed)
    con = duckdb.connect(str(staging))
    try:
        con.execute(SCHEMA_PATH.read_text(encoding="utf-8"))
        for table in ("data_provenance", "branches", "users", "skus"):
            _insert_frame(con, table, reference[table])
        _insert_frame(con, "calendar_days", result.calendar)
        _insert_frame(con, "daily_sales", result.daily_sales)
        _insert_frame(con, "sim_diagnostics", result.sim_diagnostics)
        _insert_frame(con, "inventory_snapshots", result.inventory_snapshots)
        rows = con.execute("SELECT COUNT(*) FROM daily_sales").fetchone()[0]
        expected_rows = EXPECTED_HISTORY_DAYS * len(catalog.BRANCHES) * len(catalog.SKUS)
        if rows != expected_rows:
            raise RuntimeError(f"daily_sales has {rows} rows, expected {expected_rows}")
        stockout_rate, waste_rate = con.execute("""
            SELECT 100.0 * AVG(CASE WHEN d.stockout_flag THEN 1.0 ELSE 0.0 END),
                   100.0 * SUM(CASE WHEN s.is_perishable THEN d.waste_qty END)
                     / SUM(CASE WHEN s.is_perishable THEN d.waste_qty + d.observed_sales_qty END)
            FROM daily_sales d JOIN skus s ON s.sku_id = d.sku_id
        """).fetchone()
        con.execute("CHECKPOINT")
    except Exception:
        con.close()
        _remove_database_files(staging)
        raise
    con.close()
    db_path.with_name(db_path.name + ".wal").unlink(missing_ok=True)  # stale WAL of old file
    os.replace(staging, db_path)
    return BuildSummary(
        db_path,
        seed,
        int(rows),
        round(float(stockout_rate), 3),
        round(float(waste_rate), 3),
        round(time.perf_counter() - started, 2),
    )


def is_already_seeded(db_path: Path, seed: int = RANDOM_SEED) -> bool:
    """True when ``db_path`` already holds this exact dataset (used by ``--if-missing``)."""
    if not Path(db_path).exists():
        return False
    try:
        con = duckdb.connect(str(db_path), read_only=True)
    except duckdb.Error as exc:
        LOG.warning("Existing database %s cannot be opened (%s); it will be rebuilt.", db_path, exc)
        return False
    try:
        row = con.execute(
            "SELECT dataset_id, generator_version, random_seed FROM data_provenance"
        ).fetchone()
        rows = con.execute("SELECT COUNT(*) FROM daily_sales").fetchone()[0]
    except duckdb.Error as exc:
        LOG.warning("Existing database %s is incomplete (%s); it will be rebuilt.", db_path, exc)
        return False
    finally:
        con.close()
    expected_rows = EXPECTED_HISTORY_DAYS * len(catalog.BRANCHES) * len(catalog.SKUS)
    return row == (DATASET_ID, GENERATOR_VERSION, seed) and rows == expected_rows


def resolve_demo_password() -> str:
    configured = os.environ.get(DEMO_PASSWORD_ENV_VAR, "")
    if configured.strip():
        return configured
    LOG.warning(
        "%s is not set; demo accounts use the public demo password documented in the README.",
        DEMO_PASSWORD_ENV_VAR,
    )
    return PUBLIC_DEMO_PASSWORD


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build the simulated ParLine database.")
    parser.add_argument(
        "--db",
        type=Path,
        default=None,
        help="DuckDB file (default: PARLINE_DB_PATH or backend/parline.duckdb)",
    )
    parser.add_argument(
        "--if-missing",
        action="store_true",
        help="skip when the same dataset (id, version, seed) is already present",
    )
    parser.add_argument("--seed", type=int, default=RANDOM_SEED, help="random seed (recorded)")
    load_local_env()
    args = parser.parse_args(argv)
    logging.basicConfig(
        level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s"
    )
    db_path = args.db or default_db_path()
    if args.if_missing and is_already_seeded(db_path, args.seed):
        LOG.info(
            "Dataset %s (seed %s) already present in %s; nothing to do.",
            DATASET_ID,
            args.seed,
            db_path,
        )
        return 0
    summary = build_database(db_path, seed=args.seed, demo_password=resolve_demo_password())
    LOG.info(
        "Built %s in %.1fs: %s daily_sales rows (SIMULATED), stockout rate %.2f%% of "
        "branch-SKU-days, perishable waste rate %.2f%% of units.",
        summary.db_path,
        summary.elapsed_seconds,
        summary.daily_sales_rows,
        summary.stockout_rate_pct,
        summary.perishable_waste_rate_pct,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
