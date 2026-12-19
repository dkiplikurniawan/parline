"""Leakage-safe panel loading and feature construction for the ParLine forecasters.

The panel is a dense ``days x series`` view of the OBSERVABLE tables (``daily_sales`` via
``v_daily_inventory_metrics``) plus the business calendar. Latent demand from
``sim_diagnostics`` is deliberately not loaded here: it is evaluation-only and lives in
``forecasting.load_latent_demand``.

Leakage rule: a forecast made at origin day ``t`` for target day ``T = t + h`` may use
observed data from days ``<= t`` and the calendar of day ``T`` (holidays and paydays are
scheduled in advance). ``tests/test_forecasting.py`` proves it by rewriting every value
after an origin and checking that the features for that origin do not change.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, timedelta

import duckdb
import numpy as np
import pandas as pd

SEASON_CODES = ("none", "ramadan", "pre_lebaran", "lebaran_week", "year_end", "school_break")
SCALE_OFFSET = 1.0  # added to the 28-day mean so near-zero series keep a usable scale

FEATURE_NAMES = (
    "horizon_day",
    "target_dow",
    "target_is_weekend",
    "target_is_payday",
    "target_is_holiday",
    "target_season",
    "target_day_of_month",
    "branch",
    "sku",
    "category",
    "store_format",
    "is_perishable",
    "shelf_life_days",
    "log_price",
    "log_scale",
    "rel_mean_7",
    "rel_std_28",
    "trend_ratio",
    "stockout_days_28",
    "rel_same_dow_last",
    "same_dow_last_stockout",
    "rel_same_dow_mean_4",
    "rel_last_value",
)
CATEGORICAL_FEATURES = ("target_dow", "target_season", "branch", "sku", "category", "store_format")


@dataclass(frozen=True)
class Calendar:
    """Business calendar arrays indexed by day offset from ``start`` (extends past history)."""

    start: date
    day_of_week: np.ndarray  # ISO 8601, 1 = Monday
    is_weekend: np.ndarray
    is_payday: np.ndarray
    is_holiday: np.ndarray
    season_code: np.ndarray  # index into SEASON_CODES
    day_of_month: np.ndarray
    holiday_name: tuple[str | None, ...]

    def __len__(self) -> int:
        return len(self.day_of_week)

    def date_at(self, index: int) -> date:
        return self.start + timedelta(days=int(index))


@dataclass(frozen=True)
class Panel:
    """Observable history as ``(days, series)`` arrays; series are branch x SKU pairs."""

    start: date
    series: pd.DataFrame  # positional index == series index
    sales: np.ndarray  # observed (censored) unit sales, float64
    stockout: np.ndarray  # True when the day sold out (sales are a lower bound on demand)
    closing: np.ndarray  # closing stock, int64
    received: np.ndarray  # units received that morning, int64
    waste: np.ndarray  # units expired at the end of the day, int64
    est_lost: np.ndarray  # observable-only censored-demand estimate from the M2 view
    calendar: Calendar

    @property
    def n_days(self) -> int:
        return int(self.sales.shape[0])

    @property
    def n_series(self) -> int:
        return int(self.sales.shape[1])

    @property
    def last_index(self) -> int:
        return self.n_days - 1

    def date_at(self, index: int) -> date:
        return self.start + timedelta(days=int(index))

    def index_of(self, day: date) -> int:
        return (day - self.start).days


@dataclass(frozen=True)
class HistoryFeatures:
    """Per-day rolling statistics; row ``t`` only depends on days ``<= t``."""

    mean_7: np.ndarray
    mean_28: np.ndarray
    std_28: np.ndarray
    mean_28_prev: np.ndarray  # mean of days t-55 .. t-28
    stockout_days_28: np.ndarray
    same_dow_mean_4: np.ndarray  # mean of days t, t-7, t-14, t-21 (non-stockout)
    scale: np.ndarray  # mean_28 (raw mean when every day sold out) + SCALE_OFFSET


@dataclass(frozen=True)
class FeatureBlock:
    """Feature rows for every (origin, horizon) pair x series, pair-major order."""

    X: np.ndarray  # float32 (rows, len(FEATURE_NAMES))
    origin: np.ndarray
    horizon: np.ndarray
    series: np.ndarray
    scale: np.ndarray

    @property
    def target(self) -> np.ndarray:
        return self.origin + self.horizon


# ---------------------------------------------------------------------------
# Loading
# ---------------------------------------------------------------------------
def _load_calendar(con: duckdb.DuckDBPyConnection, start: date) -> Calendar:
    frame = con.execute(
        """
        SELECT cal_date, day_of_week, is_weekend, is_payday, is_holiday, holiday_name,
               COALESCE(season_label, 'none') AS season_label
        FROM calendar_days
        WHERE cal_date >= ?
        ORDER BY cal_date
        """,
        [start],
    ).df()
    if frame.empty:
        raise ValueError("calendar_days is empty; build the database with data_pipeline first")
    days = pd.to_datetime(frame["cal_date"]).dt.date
    expected = [start + timedelta(days=i) for i in range(len(frame))]
    if list(days) != expected:
        raise ValueError("calendar_days must be gap-free from the history start date")
    unknown = set(frame["season_label"]) - set(SEASON_CODES)
    if unknown:
        raise ValueError(f"unknown season labels in calendar_days: {sorted(unknown)}")
    season_index = {label: code for code, label in enumerate(SEASON_CODES)}
    return Calendar(
        start=start,
        day_of_week=frame["day_of_week"].to_numpy(np.int64),
        is_weekend=frame["is_weekend"].to_numpy(bool),
        is_payday=frame["is_payday"].to_numpy(bool),
        is_holiday=frame["is_holiday"].to_numpy(bool),
        season_code=frame["season_label"].map(season_index).to_numpy(np.int64),
        day_of_month=np.array([d.day for d in days], dtype=np.int64),
        holiday_name=tuple(None if pd.isna(v) else str(v) for v in frame["holiday_name"]),
    )


def load_panel(
    con: duckdb.DuckDBPyConnection,
    series_filter: tuple[tuple[str, str], ...] | None = None,
) -> Panel:
    """Load the observable history into dense arrays (optionally a subset of series)."""
    start, end = con.execute(
        "SELECT history_start_date, history_end_date FROM data_provenance"
    ).fetchone()
    series = con.execute(
        """
        SELECT b.branch_id, s.sku_id, s.category, s.is_perishable, s.shelf_life_days,
               s.lead_time_days, s.min_order_qty, s.unit_cost, s.selling_price,
               b.store_format
        FROM branches AS b CROSS JOIN skus AS s
        ORDER BY b.branch_id, s.sku_id
        """
    ).df()
    if series_filter is not None:
        wanted = set(series_filter)
        keep = [
            (b, s) in wanted for b, s in zip(series["branch_id"], series["sku_id"], strict=True)
        ]
        series = series[keep]
        if len(series) != len(wanted):
            raise ValueError("series_filter names branch/SKU pairs that do not exist")
    series = series.reset_index(drop=True)
    n_days = (end - start).days + 1
    n_series = len(series)

    daily = con.execute(
        """
        SELECT sale_date, branch_id, sku_id, observed_sales_qty, stockout_flag,
               closing_stock_qty, received_qty, waste_qty, est_lost_units
        FROM v_daily_inventory_metrics
        WHERE sale_date BETWEEN ? AND ?
        """,
        [start, end],
    ).df()
    keys = series[["branch_id", "sku_id"]].assign(series_idx=np.arange(n_series))
    daily = daily.merge(keys, on=["branch_id", "sku_id"], how="inner")
    if len(daily) != n_days * n_series:
        raise ValueError(
            f"history is incomplete: {len(daily)} rows for {n_days} days x {n_series} series"
        )
    day_idx = (pd.to_datetime(daily["sale_date"]) - pd.Timestamp(start)).dt.days.to_numpy()
    col_idx = daily["series_idx"].to_numpy()

    def dense(column: str, dtype: type) -> np.ndarray:
        out = np.zeros((n_days, n_series), dtype=dtype)
        out[day_idx, col_idx] = daily[column].to_numpy(dtype)
        return out

    return Panel(
        start=start,
        series=series,
        sales=dense("observed_sales_qty", np.float64),
        stockout=dense("stockout_flag", bool),
        closing=dense("closing_stock_qty", np.int64),
        received=dense("received_qty", np.int64),
        waste=dense("waste_qty", np.int64),
        est_lost=dense("est_lost_units", np.float64),
        calendar=_load_calendar(con, start),
    )


# ---------------------------------------------------------------------------
# History statistics (trailing windows only)
# ---------------------------------------------------------------------------
def _shift_down(values: np.ndarray, periods: int) -> np.ndarray:
    """Row ``t`` of the result holds row ``t - periods`` of ``values`` (NaN before the start)."""
    out = np.full(values.shape, np.nan)
    out[periods:] = values[:-periods]
    return out


def compute_history(panel: Panel) -> HistoryFeatures:
    masked = np.where(panel.stockout, np.nan, panel.sales)  # censored days are not demand
    frame = pd.DataFrame(masked)
    mean_28 = frame.rolling(28, min_periods=7).mean().to_numpy()
    raw_mean_28 = pd.DataFrame(panel.sales).rolling(28, min_periods=1).mean().to_numpy()

    lagged = np.stack([masked] + [_shift_down(masked, 7 * k) for k in (1, 2, 3)])
    valid = ~np.isnan(lagged)
    counts = valid.sum(axis=0)
    sums = np.where(valid, lagged, 0.0).sum(axis=0)
    same_dow_mean_4 = np.divide(sums, counts, out=np.full(sums.shape, np.nan), where=counts > 0)

    return HistoryFeatures(
        mean_7=frame.rolling(7, min_periods=3).mean().to_numpy(),
        mean_28=mean_28,
        std_28=frame.rolling(28, min_periods=7).std().to_numpy(),
        mean_28_prev=_shift_down(mean_28, 28),
        stockout_days_28=pd.DataFrame(panel.stockout.astype(float))
        .rolling(28, min_periods=1)
        .sum()
        .to_numpy(),
        same_dow_mean_4=same_dow_mean_4,
        scale=np.where(np.isnan(mean_28), raw_mean_28, mean_28) + SCALE_OFFSET,
    )


def same_weekday_anchor(origin: np.ndarray, horizon: np.ndarray) -> np.ndarray:
    """Latest day at or before the origin that shares the target's weekday."""
    return origin + horizon - 7 * np.ceil(horizon / 7).astype(np.int64)


# ---------------------------------------------------------------------------
# Feature matrix
# ---------------------------------------------------------------------------
def _static_codes(series: pd.DataFrame) -> dict[str, np.ndarray]:
    def codes(column: str) -> np.ndarray:
        return pd.Categorical(series[column], categories=sorted(series[column].unique())).codes

    return {
        "branch": codes("branch_id"),
        "sku": np.array([int(s[3:]) for s in series["sku_id"]], dtype=np.int64),
        "category": codes("category"),
        "store_format": codes("store_format"),
        "is_perishable": series["is_perishable"].to_numpy(np.int64),
        "shelf_life_days": series["shelf_life_days"].to_numpy(np.int64),
        "log_price": np.log(series["selling_price"].to_numpy(np.float64)),
    }


def build_features(
    panel: Panel,
    history: HistoryFeatures,
    origins: np.ndarray,
    horizons: np.ndarray,
) -> FeatureBlock:
    """Features for paired ``(origins[i], horizons[i])`` x every series in the panel."""
    origins = np.asarray(origins, dtype=np.int64)
    horizons = np.asarray(horizons, dtype=np.int64)
    if origins.shape != horizons.shape or origins.ndim != 1:
        raise ValueError("origins and horizons must be 1-D arrays of the same length")
    if len(origins) == 0:
        raise ValueError("at least one (origin, horizon) pair is required")
    if horizons.min() < 1:
        raise ValueError("horizons start at 1 (a forecast never targets its own origin)")
    if origins.min() < 0 or origins.max() > panel.last_index:
        raise ValueError("origins must lie inside the observed history")
    if (origins + horizons).max() >= len(panel.calendar):
        raise ValueError("calendar_days does not reach the furthest target date")

    n = panel.n_series
    t = np.repeat(origins, n)
    h = np.repeat(horizons, n)
    s = np.tile(np.arange(n), len(origins))
    target = t + h
    anchor = same_weekday_anchor(t, h)
    if np.any(anchor > t):  # defensive: the anchor must never pass the origin
        raise AssertionError("same-weekday anchor is after the origin")
    anchor_ok = anchor >= 0
    anchor_c = np.where(anchor_ok, anchor, 0)

    cal = panel.calendar
    static = _static_codes(panel.series)
    scale = history.scale[t, s]
    prev = history.mean_28_prev[t, s]
    trend = np.divide(history.mean_28[t, s], prev, out=np.full(len(t), np.nan), where=(prev > 0))
    columns = {
        "horizon_day": h,
        "target_dow": cal.day_of_week[target],
        "target_is_weekend": cal.is_weekend[target],
        "target_is_payday": cal.is_payday[target],
        "target_is_holiday": cal.is_holiday[target],
        "target_season": cal.season_code[target],
        "target_day_of_month": cal.day_of_month[target],
        "branch": static["branch"][s],
        "sku": static["sku"][s],
        "category": static["category"][s],
        "store_format": static["store_format"][s],
        "is_perishable": static["is_perishable"][s],
        "shelf_life_days": static["shelf_life_days"][s],
        "log_price": static["log_price"][s],
        "log_scale": np.log(scale),
        "rel_mean_7": history.mean_7[t, s] / scale,
        "rel_std_28": history.std_28[t, s] / scale,
        "trend_ratio": trend,
        "stockout_days_28": history.stockout_days_28[t, s],
        "rel_same_dow_last": np.where(anchor_ok, panel.sales[anchor_c, s], np.nan) / scale,
        "same_dow_last_stockout": np.where(anchor_ok, panel.stockout[anchor_c, s], np.nan),
        "rel_same_dow_mean_4": np.where(anchor_ok, history.same_dow_mean_4[anchor_c, s], np.nan)
        / scale,
        "rel_last_value": panel.sales[t, s] / scale,
    }
    X = np.column_stack([np.asarray(columns[name], dtype=np.float32) for name in FEATURE_NAMES])
    return FeatureBlock(X=X, origin=t, horizon=h, series=s, scale=scale)


def pairs_before(limit: int, first_origin: int, max_horizon: int, stride: int) -> np.ndarray:
    """(origin, horizon) pairs whose target is <= ``limit``; origins step back by ``stride``."""
    pairs = [
        (origin, horizon)
        for origin in range(limit - 1, first_origin - 1, -stride)
        for horizon in range(1, max_horizon + 1)
        if origin + horizon <= limit
    ]
    return np.array(pairs, dtype=np.int64).reshape(-1, 2)


def pairs_between(first_origin: int, last_target: int, max_horizon: int) -> np.ndarray:
    """Every (origin, horizon) with origin >= ``first_origin`` and target <= ``last_target``."""
    pairs = [
        (origin, horizon)
        for origin in range(first_origin, last_target)
        for horizon in range(1, max_horizon + 1)
        if origin + horizon <= last_target
    ]
    return np.array(pairs, dtype=np.int64).reshape(-1, 2)
