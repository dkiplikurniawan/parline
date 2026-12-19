"""Rolling-origin backtest, conformal calibration, cost replay and production forecasts.

Usage (from ``backend/``)::

    python -m data.forecasting               # backtest + production run + artifacts + DB rows
    python -m data.forecasting --if-missing  # skip when the same configuration already ran

Design (every number this script writes comes from running it on SIMULATED data):

* Origins. ``n_origins`` forecast origins spaced 14 days apart; the 14-day test windows tile
  the end of the history. The 30-day variant reuses the origins whose 30 days still fit.
* Splits per origin ``o``. LightGBM trains on targets ``<= o - calibration_days``; the next
  ``calibration_days`` days are the conformal calibration window; the test window starts at
  ``o + 1``. Nothing after ``o`` is used before evaluation.
* Models. Seasonal naive, AutoETS (statsmodels), and a global direct multi-horizon LightGBM
  quantile model in three flavours: raw, a simple in-sample error buffer, split-conformal.
* Accuracy is scored on observed sales with censored stockout days excluded (reported).
* The cost replay costs each model's reorder policy against the simulator's latent demand
  (``sim_diagnostics``). That table is read ONLY by :func:`load_latent_demand`, an
  evaluation-only path that never feeds features, fitting or calibration.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import logging
import os
import platform
import sys
import time
from dataclasses import asdict, dataclass, field
from datetime import UTC, date, datetime
from pathlib import Path
from typing import Any

import duckdb
import numpy as np
import pandas as pd

from data import catalog
from data.conformal import (
    DailyCalibration,
    WindowCalibration,
    calibrate_daily,
    calibrate_windows,
)
from data.forecast_features import (
    SEASON_CODES,
    HistoryFeatures,
    Panel,
    build_features,
    compute_history,
    load_panel,
    pairs_before,
    pairs_between,
)
from data.forecast_models import (
    QUANTILES,
    Z_90,
    EtsDiagnostics,
    LgbmSettings,
    LightGBMUnavailableError,
    auto_ets_forecasts,
    finalize_quantiles,
    fit_lgbm_quantiles,
    require_lightgbm,
    seasonal_naive,
)
from data.paths import default_artifacts_dir, default_db_path, load_local_env
from data.reorder import (
    SERVICE_LEVELS,
    ConformalWindows,
    ItemState,
    NormalApproxWindows,
    WindowDay,
    WindowModel,
    demand_context,
    explain,
    recommend_order,
)

LOG = logging.getLogger("parline.forecasting")
FORECASTER_VERSION = "1.0.0"
GENERATOR = "backend/data/forecasting.py"
DISCLAIMER = (
    "Backtest on simulated demo data for a fictional retail chain. Not real business results."
)
MODEL_ORDER = (
    "seasonal_naive",
    "auto_ets",
    "lgbm_quantile_raw",
    "lgbm_error_buffer",
    "lgbm_conformal",
)
MODEL_LABELS = {
    "seasonal_naive": "Seasonal naive",
    "auto_ets": "AutoETS",
    "lgbm_quantile_raw": "LightGBM quantile (raw)",
    "lgbm_error_buffer": "LightGBM + error buffer",
    "lgbm_conformal": "LightGBM + conformal",
}
INTERVAL_METHODS = {
    "seasonal_naive": "empirical band of one-week-ahead naive errors (uncalibrated)",
    "auto_ets": "ETS model-based 80% prediction interval (uncalibrated)",
    "lgbm_quantile_raw": "LightGBM quantile regression (uncalibrated)",
    "lgbm_error_buffer": "p50 +/- 1.2816 x std of in-sample training residuals (uncalibrated)",
    "lgbm_conformal": "split-conformal shift fitted on a dedicated calibration window",
}
ABLATION_POLICY = "lgbm_conformal_observed_totals"
BIG_EXPIRY = 10**9  # non-perishables never expire inside the replay


class ForecastRunInUseError(RuntimeError):
    """Purchase orders reference existing forecast runs, so they cannot be replaced."""


@dataclass(frozen=True)
class ForecastConfig:
    calibration_days: int = 42
    test_horizon: int = 14
    long_horizon: int = 30
    n_origins: int = 6
    origin_spacing: int = 14
    train_stride: int = 5
    min_history: int = 56
    ets_window: int = 182
    replay_days: int = 14
    service_level: float = 0.90
    explain_horizon: int = 7
    window_starts: int = 20
    window_max_length: int = 14
    lgbm: LgbmSettings = field(default_factory=LgbmSettings)
    workers: int = max(1, min(8, (os.cpu_count() or 2) - 1))
    series_filter: tuple[tuple[str, str], ...] | None = None

    def fingerprint(self, dataset: dict[str, Any]) -> str:
        payload = {
            "forecaster_version": FORECASTER_VERSION,
            "dataset": dataset,
            "config": {k: v for k, v in asdict(self).items() if k != "workers"},
        }
        return hashlib.sha256(json.dumps(payload, sort_keys=True, default=str).encode()).hexdigest()


# ---------------------------------------------------------------------------
# Evaluation-only data (simulation ground truth)
# ---------------------------------------------------------------------------
def load_latent_demand(con: duckdb.DuckDBPyConnection, panel: Panel) -> np.ndarray:
    """EVALUATION ONLY: uncensored simulated demand, ``(days, series)``.

    Used to cost reorder policies and as a labelled diagnostic. Never passed to feature
    building, model fitting or calibration.
    """
    frame = con.execute(
        "SELECT sale_date, branch_id, sku_id, latent_demand_qty FROM sim_diagnostics"
    ).df()
    keys = panel.series[["branch_id", "sku_id"]].assign(series_idx=np.arange(panel.n_series))
    frame = frame.merge(keys, on=["branch_id", "sku_id"], how="inner")
    day = (pd.to_datetime(frame["sale_date"]) - pd.Timestamp(panel.start)).dt.days.to_numpy()
    inside = (day >= 0) & (day < panel.n_days)
    latent = np.full((panel.n_days, panel.n_series), -1, dtype=np.int64)
    latent[day[inside], frame["series_idx"].to_numpy()[inside]] = frame[
        "latent_demand_qty"
    ].to_numpy()[inside]
    if (latent < 0).any():
        raise ValueError("sim_diagnostics does not cover every history day and series")
    return latent


# ---------------------------------------------------------------------------
# One forecast origin: train, calibrate, predict
# ---------------------------------------------------------------------------
@dataclass
class CutoffResult:
    origin: int
    label_end: int  # last training target index; calibration targets are label_end+1..origin
    training_rows: int
    censored_training_rows: int
    raw: np.ndarray  # (K, N, 3)
    conformal: np.ndarray
    error_buffer: np.ndarray
    daily: DailyCalibration
    windows: WindowCalibration  # censoring-adjusted window totals (production policy)
    windows_observed: WindowCalibration  # ablation: observed totals, censoring ignored
    buffer_sigma: np.ndarray  # (K + 1,) scaled in-sample residual std per horizon
    fit_seconds: float


def fit_cutoff(
    panel: Panel, history: HistoryFeatures, origin: int, config: ForecastConfig
) -> CutoffResult:
    started = time.perf_counter()
    k_max = config.long_horizon
    label_end = origin - config.calibration_days
    if label_end - config.min_history < 28:
        raise ValueError(f"origin {origin} leaves too little training history")

    train = pairs_before(label_end, config.min_history, k_max, config.train_stride)
    block = build_features(panel, history, train[:, 0], train[:, 1])
    if block.target.max() > label_end:  # defensive: no training label may be calibration data
        raise AssertionError("training target inside the calibration window")
    y = panel.sales[block.target, block.series]
    censored = panel.stockout[block.target, block.series]
    keep = ~censored
    y_scaled = y / block.scale
    boosters = fit_lgbm_quantiles(block.X[keep], y_scaled[keep], config.lgbm)

    residual = y_scaled[keep] - boosters.boosters[0.5].predict(block.X[keep])
    horizon_kept = block.horizon[keep]
    buffer_sigma = np.full(k_max + 1, np.nan)
    for h in range(1, k_max + 1):
        buffer_sigma[h] = float(np.std(residual[horizon_kept == h], ddof=1))

    cal = pairs_between(label_end, origin, k_max)
    cblock = build_features(panel, history, cal[:, 0], cal[:, 1])
    if cblock.target.min() <= label_end or cblock.target.max() > origin:
        raise AssertionError("calibration targets must lie in (label_end, origin]")
    craw = boosters.predict(cblock.X, cblock.scale)
    cy = panel.sales[cblock.target, cblock.series]
    ccens = panel.stockout[cblock.target, cblock.series]
    daily = calibrate_daily(cy, ccens, craw, cblock.scale, cblock.horizon, k_max)

    n_cal_origins = origin - label_end
    raw_grid = np.zeros((n_cal_origins, k_max, panel.n_series, len(QUANTILES)))
    adjusted = np.full((n_cal_origins, k_max, panel.n_series), np.nan)
    observed = np.full((n_cal_origins, k_max, panel.n_series), np.nan)
    ci, hi = cblock.origin - label_end, cblock.horizon - 1
    raw_grid[ci, hi, cblock.series] = craw
    adjusted[ci, hi, cblock.series] = cy + panel.est_lost[cblock.target, cblock.series]
    observed[ci, hi, cblock.series] = cy
    starts = range(1, config.window_starts + 1)
    windows = calibrate_windows(raw_grid, adjusted, starts, config.window_max_length)
    windows_observed = calibrate_windows(raw_grid, observed, starts, config.window_max_length)

    horizons = np.arange(1, k_max + 1)
    tblock = build_features(panel, history, np.full(k_max, origin), horizons)
    raw_flat = boosters.predict(tblock.X, tblock.scale)
    conformal_flat = daily.apply(raw_flat, tblock.scale, tblock.horizon)
    band = Z_90 * buffer_sigma[tblock.horizon] * tblock.scale
    p50 = raw_flat[:, 1]
    buffer_flat = finalize_quantiles(np.column_stack([p50 - band, p50, p50 + band]))
    shape = (k_max, panel.n_series, len(QUANTILES))
    return CutoffResult(
        origin=origin,
        label_end=label_end,
        training_rows=int(keep.sum()),
        censored_training_rows=int(censored.sum()),
        raw=raw_flat.reshape(shape),
        conformal=conformal_flat.reshape(shape),
        error_buffer=buffer_flat.reshape(shape),
        daily=daily,
        windows=windows,
        windows_observed=windows_observed,
        buffer_sigma=buffer_sigma,
        fit_seconds=round(time.perf_counter() - started, 2),
    )


# ---------------------------------------------------------------------------
# Accuracy metrics
# ---------------------------------------------------------------------------
def mase_scales(panel: Panel, origin: int) -> np.ndarray:
    """In-sample seasonal-naive (lag 7) MAE per series over days 7..origin."""
    diffs = np.abs(panel.sales[7 : origin + 1] - panel.sales[: origin - 6])
    return diffs.mean(axis=0)


def score_frame(
    panel: Panel,
    latent: np.ndarray,
    forecasts: dict[str, dict[int, np.ndarray]],
    origins: list[int],
    horizon: int,
) -> pd.DataFrame:
    """Long table of every scored point (model x origin x horizon x series)."""
    pieces = []
    categories = panel.series["category"].to_numpy()
    perishable = panel.series["is_perishable"].to_numpy(bool)
    for origin in origins:
        if origin + horizon > panel.last_index:
            raise ValueError("test window runs past the history")
        scale = mase_scales(panel, origin)
        for model in MODEL_ORDER:
            q = forecasts[model][origin][:horizon]  # (H, N, 3)
            h_idx, s_idx = np.meshgrid(np.arange(horizon), np.arange(panel.n_series), indexing="ij")
            h_idx, s_idx = h_idx.ravel(), s_idx.ravel()
            target = origin + 1 + h_idx
            pieces.append(
                pd.DataFrame(
                    {
                        "model_name": model,
                        "origin": origin,
                        "horizon_day": h_idx + 1,
                        "series": s_idx,
                        "branch_id": panel.series["branch_id"].to_numpy()[s_idx],
                        "category": categories[s_idx],
                        "is_perishable": perishable[s_idx],
                        "actual": panel.sales[target, s_idx],
                        "censored": panel.stockout[target, s_idx],
                        "latent": latent[target, s_idx],
                        "p10": q[h_idx, s_idx, 0],
                        "p50": q[h_idx, s_idx, 1],
                        "p90": q[h_idx, s_idx, 2],
                        "mase_scale": scale[s_idx],
                    }
                )
            )
    return pd.concat(pieces, ignore_index=True)


def accuracy(frame: pd.DataFrame) -> dict[str, Any]:
    ok = frame[~frame["censored"]]
    a, p10, p50, p90 = (ok[c].to_numpy(float) for c in ("actual", "p10", "p50", "p90"))
    abs_err = np.abs(a - p50)
    scaled = ok["mase_scale"].to_numpy(float)
    usable = scaled > 0
    pinball = np.where(a >= p90, 0.9 * (a - p90), 0.1 * (p90 - a))
    latent = frame["latent"].to_numpy(float)
    return {
        "n_points": len(frame),
        "n_evaluated": len(ok),
        "n_excluded_stockout": int(frame["censored"].sum()),
        "excluded_stockout_pct": round(100.0 * frame["censored"].mean(), 3),
        "mase": round(float(np.mean(abs_err[usable] / scaled[usable])), 4),
        "wape_pct": round(100.0 * abs_err.sum() / a.sum(), 3),
        "bias_pct": round(100.0 * (p50.sum() - a.sum()) / a.sum(), 3),
        "pinball_p90": round(float(pinball.mean()), 4),
        "coverage_p90_pct": round(100.0 * float(np.mean(a <= p90)), 3),
        "interval_coverage_p10_p90_pct": round(100.0 * float(np.mean((a >= p10) & (a <= p90))), 3),
        # Diagnostic only (simulation ground truth, every day including stockouts).
        "coverage_p90_vs_latent_pct": round(
            100.0 * float(np.mean(latent <= frame["p90"].to_numpy(float))), 3
        ),
    }


def segment_rows(frame: pd.DataFrame, variant: str) -> list[dict[str, Any]]:
    rows = []
    frame = frame.assign(
        horizon_bucket=pd.cut(
            frame["horizon_day"], [0, 7, 14, 30], labels=["1-7", "8-14", "15-30"]
        ).astype(str),
        perishability=np.where(frame["is_perishable"], "perishable", "non_perishable"),
    )
    for dimension in ("horizon_bucket", "category", "branch_id", "perishability", "horizon_day"):
        for (model, value), group in frame.groupby(["model_name", dimension], sort=True):
            rows.append(
                {
                    "variant": variant,
                    "model_name": model,
                    "dimension": dimension,
                    "value": str(value),
                    **accuracy(group),
                }
            )
    return rows


# ---------------------------------------------------------------------------
# Cost replay (evaluation only: latent demand)
# ---------------------------------------------------------------------------
def replay_series(
    item: ItemState,
    windows: WindowModel,
    latent: np.ndarray,
    initial_stock: int,
    pipeline: dict[int, int],
    review_days: set[int],
    horizon_days: int,
    service_level: float,
) -> np.ndarray:
    """Simulate one series for ``len(latent)`` days; returns
    ``[demand, sold, lost, waste, ordered]`` in units.

    Morning: deliveries arrive, then (on review days) the policy orders for arrival on
    ``k + lead``. Day: latent demand is served first-in-first-out. Evening: expired lots
    are wasted. Orders that would arrive after the replay are not placed.
    """
    days = len(latent)
    shelf, lead = item.shelf_life_days, item.lead_time_days
    lots: list[list[int]] = []
    if initial_stock > 0:
        lots.append([shelf - 1 if item.is_perishable else BIG_EXPIRY, int(initial_stock)])
    arrivals = dict(pipeline)
    demand_total = sold_total = waste_total = ordered_total = 0
    for k in range(1, days + 1):
        arriving = arrivals.pop(k, 0)
        if arriving > 0:
            lots.append([k + shelf - 1 if item.is_perishable else BIG_EXPIRY, arriving])
        if k in review_days and k + lead <= days:
            state = ItemState(
                is_perishable=item.is_perishable,
                shelf_life_days=shelf,
                lead_time_days=lead,
                min_order_qty=item.min_order_qty,
                unit_cost=item.unit_cost,
                selling_price=item.selling_price,
                on_hand_qty=sum(qty for _, qty in lots),
                on_order_qty=sum(qty for day, qty in arrivals.items() if day > k),
            )
            decision = recommend_order(
                state, windows, horizon_days, service_level, decision_offset=k, with_costs=False
            )
            if decision.order_qty > 0:
                arrivals[k + lead] = arrivals.get(k + lead, 0) + decision.order_qty
                ordered_total += decision.order_qty
        demand = int(latent[k - 1])
        remaining = demand
        for lot in lots:
            if remaining == 0:
                break
            take = min(lot[1], remaining)
            lot[1] -= take
            remaining -= take
        sold = demand - remaining
        expired = sum(qty for expiry, qty in lots if expiry <= k)
        lots = [lot for lot in lots if lot[1] > 0 and lot[0] > k]
        demand_total += demand
        sold_total += sold
        waste_total += expired
    return np.array(
        [demand_total, sold_total, demand_total - sold_total, waste_total, ordered_total]
    )


def _item_static(panel: Panel, j: int) -> ItemState:
    row = panel.series.iloc[j]
    return ItemState(
        is_perishable=bool(row["is_perishable"]),
        shelf_life_days=int(row["shelf_life_days"]),
        lead_time_days=int(row["lead_time_days"]),
        min_order_qty=int(row["min_order_qty"]),
        unit_cost=int(row["unit_cost"]),
        selling_price=int(row["selling_price"]),
        on_hand_qty=0,
        on_order_qty=0,
    )


REVIEW_WEEKDAY = {branch.branch_id: branch.review_weekday for branch in catalog.BRANCHES}


def replay_policy(
    panel: Panel,
    latent: np.ndarray,
    origin: int,
    window_model_for: Any,
    service_level: float,
    days: int,
) -> np.ndarray:
    """Replay one policy for every series from ``origin``; returns ``(N, 5)`` unit totals."""
    out = np.zeros((panel.n_series, 5), dtype=np.int64)
    for j in range(panel.n_series):
        item = _item_static(panel, j)
        if item.is_perishable:
            review = set(range(1, days + 1))
            horizon = 1  # delivered daily: each order covers the next day
        else:
            weekday = REVIEW_WEEKDAY[panel.series.at[j, "branch_id"]]
            review = {
                k for k in range(1, days + 1) if panel.calendar.day_of_week[origin + k] == weekday
            }
            horizon = 7  # weekly review: each order covers a week
        pipeline = {
            k: int(panel.received[origin + k, j])
            for k in range(1, item.lead_time_days + 1)
            if panel.received[origin + k, j] > 0
        }
        out[j] = replay_series(
            item,
            window_model_for(j),
            latent[origin + 1 : origin + 1 + days, j],
            int(panel.closing[origin, j]),
            pipeline,
            review,
            horizon,
            service_level,
        )
    return out


def cost_rows(
    panel: Panel, policy: str, service_level: float | None, units: np.ndarray
) -> list[dict[str, Any]]:
    """Aggregate ``(N, 5)`` unit totals into IDR costs for all / perishable / non-perishable."""
    margin = (panel.series["selling_price"] - panel.series["unit_cost"]).to_numpy()
    cost = panel.series["unit_cost"].to_numpy()
    perishable = panel.series["is_perishable"].to_numpy(bool)
    rows = []
    for segment, mask in (
        ("all", np.ones(panel.n_series, bool)),
        ("perishable", perishable),
        ("non_perishable", ~perishable),
    ):
        demand, sold, lost, waste, ordered = units[mask].sum(axis=0)
        stockout_idr = int((units[mask, 2] * margin[mask]).sum())
        waste_idr = int((units[mask, 3] * cost[mask]).sum())
        rows.append(
            {
                "policy": policy,
                "service_level": service_level,
                "segment": segment,
                "demand_units": int(demand),
                "sold_units": int(sold),
                "lost_units": int(lost),
                "waste_units": int(waste),
                "ordered_units": int(ordered),
                "fill_rate_pct": round(100.0 * sold / demand, 3) if demand else None,
                "waste_rate_pct": round(100.0 * waste / (sold + waste), 3) if sold + waste else 0.0,
                "stockout_cost_idr": stockout_idr,
                "waste_cost_idr": waste_idr,
                "total_cost_idr": stockout_idr + waste_idr,
            }
        )
    return rows


# ---------------------------------------------------------------------------
# Orchestration
# ---------------------------------------------------------------------------
@dataclass
class ForecastOutputs:
    config: ForecastConfig
    dataset: dict[str, Any]
    panel: Panel
    origins: list[int]
    long_origins: list[int]
    cutoffs: dict[int, CutoffResult]
    forecasts: dict[str, dict[int, np.ndarray]]
    production: CutoffResult
    metrics: dict[str, Any]
    segments: pd.DataFrame
    costs: pd.DataFrame
    offsets: pd.DataFrame
    explainability: dict[str, Any]
    runtime_seconds: float


def dataset_identity(con: duckdb.DuckDBPyConnection) -> dict[str, Any]:
    row = con.execute(
        """
        SELECT dataset_id, generator_version, random_seed, history_start_date,
               history_end_date, business_as_of_date
        FROM data_provenance
        """
    ).fetchone()
    keys = (
        "dataset_id",
        "generator_version",
        "random_seed",
        "history_start_date",
        "history_end_date",
        "business_as_of_date",
    )
    return {
        k: (v.isoformat() if isinstance(v, date) else v) for k, v in zip(keys, row, strict=True)
    }


def backtest_origins(panel: Panel, config: ForecastConfig) -> tuple[list[int], list[int]]:
    last = panel.last_index
    origins = sorted(last - config.origin_spacing * k for k in range(1, config.n_origins + 1))
    if origins[0] - config.calibration_days - config.min_history < 28:
        raise ValueError("not enough history for the requested number of origins")
    long_origins = [o for o in origins if o + config.long_horizon <= last]
    return origins, long_origins


def _window_days(
    panel: Panel, origin: int, start: int, length: int, p50: np.ndarray
) -> list[WindowDay]:
    cal = panel.calendar
    days = []
    for offset in range(start, start + length):
        index = origin + offset
        days.append(
            WindowDay(
                day_of_week=int(cal.day_of_week[index]),
                is_payday=bool(cal.is_payday[index]),
                is_holiday=bool(cal.is_holiday[index]),
                season=SEASON_CODES[int(cal.season_code[index])],
                holiday_name=cal.holiday_name[index],
                p50=float(p50[offset - 1]),
            )
        )
    return days


def production_explainability(
    con: duckdb.DuckDBPyConnection,
    panel: Panel,
    production: CutoffResult,
    config: ForecastConfig,
    dataset: dict[str, Any],
) -> dict[str, Any]:
    snapshots = con.execute(
        "SELECT branch_id, sku_id, on_hand_qty, on_order_qty FROM inventory_snapshots"
    ).df()
    state = {
        (b, s): (int(on_hand), int(on_order))
        for b, s, on_hand, on_order in snapshots.itertuples(index=False)
    }
    origin = production.origin
    cal = panel.calendar
    items = []
    for j in range(panel.n_series):
        row = panel.series.iloc[j]
        on_hand, on_order = state[(row["branch_id"], row["sku_id"])]
        static = _item_static(panel, j)
        item = ItemState(**{**asdict(static), "on_hand_qty": on_hand, "on_order_qty": on_order})
        windows = ConformalWindows(production.raw[:, j], production.windows)
        decision = recommend_order(item, windows, config.explain_horizon, config.service_level)
        context = demand_context(
            panel.sales[: origin + 1, j],
            panel.stockout[: origin + 1, j],
            cal.day_of_week[: origin + 1],
            cal.is_payday[: origin + 1],
        )
        window = _window_days(
            panel,
            origin,
            item.lead_time_days + 1,
            config.explain_horizon,
            production.conformal[:, j, 1],
        )
        items.append(
            {
                "branch_id": row["branch_id"],
                "sku_id": row["sku_id"],
                "on_hand_qty": on_hand,
                "on_order_qty": on_order,
                "recommended_order_qty": decision.order_qty,
                "demand": decision.demand_summary(),
                "cost_estimate": {
                    "order_value_idr": decision.order_value_idr,
                    "expected_stockout_cost_idr": decision.expected_stockout_cost_idr,
                    "expected_waste_cost_idr": decision.expected_waste_cost_idr,
                },
                "explainability": explain(
                    item=item,
                    decision=decision,
                    context=context,
                    window_days=window,
                    language="en",
                ),
                "explainability_id": explain(
                    item=item,
                    decision=decision,
                    context=context,
                    window_days=window,
                    language="id",
                ),
            }
        )
    return {
        "is_simulated": True,
        "disclaimer": DISCLAIMER,
        "generator": GENERATOR,
        "run_id": production_run_id(dataset),
        "business_as_of_date": dataset["business_as_of_date"],
        "horizon_days": config.explain_horizon,
        "service_level": config.service_level,
        "model_name": "lgbm_conformal",
        "items": items,
    }


def production_run_id(dataset: dict[str, Any]) -> str:
    return "production-" + dataset["business_as_of_date"].replace("-", "")


def run_forecasting(con: duckdb.DuckDBPyConnection, config: ForecastConfig) -> ForecastOutputs:
    """Compute everything (no writes). ``con`` may be read-only."""
    require_lightgbm()  # fail before any work if LightGBM cannot load
    started = time.perf_counter()
    dataset = dataset_identity(con)
    panel = load_panel(con, config.series_filter)
    latent = load_latent_demand(con, panel)  # evaluation only
    history = compute_history(panel)
    origins, long_origins = backtest_origins(panel, config)
    LOG.info(
        "Backtest on SIMULATED data: %s series, origins %s (30-day variant: %s)",
        panel.n_series,
        [panel.date_at(o).isoformat() for o in origins],
        [panel.date_at(o).isoformat() for o in long_origins],
    )

    cutoffs: dict[int, CutoffResult] = {}
    for origin in origins + [panel.last_index]:
        cutoffs[origin] = fit_cutoff(panel, history, origin, config)
        LOG.info(
            "Origin %s: %s training rows, fitted and calibrated in %.1fs",
            panel.date_at(origin),
            cutoffs[origin].training_rows,
            cutoffs[origin].fit_seconds,
        )
    production = cutoffs.pop(panel.last_index)

    LOG.info("Fitting AutoETS for %s series x %s origins", panel.n_series, len(origins))
    ets, ets_diag = auto_ets_forecasts(
        panel, origins, config.long_horizon, config.ets_window, config.workers
    )
    forecasts: dict[str, dict[int, np.ndarray]] = {
        "seasonal_naive": {o: seasonal_naive(panel, o, config.long_horizon) for o in origins},
        "auto_ets": ets,
        "lgbm_quantile_raw": {o: cutoffs[o].raw for o in origins},
        "lgbm_error_buffer": {o: cutoffs[o].error_buffer for o in origins},
        "lgbm_conformal": {o: cutoffs[o].conformal for o in origins},
    }

    variants = {"h14": (origins, config.test_horizon)}
    if long_origins:
        variants["h30"] = (long_origins, config.long_horizon)
    summaries: dict[str, list[dict[str, Any]]] = {}
    segment_list: list[dict[str, Any]] = []
    for variant, (variant_origins, horizon) in variants.items():
        frame = score_frame(panel, latent, forecasts, variant_origins, horizon)
        summaries[variant] = [
            {"model_name": m, **accuracy(frame[frame["model_name"] == m])} for m in MODEL_ORDER
        ]
        segment_list.extend(segment_rows(frame, variant))

    LOG.info("Replaying reorder policies against latent demand (evaluation only)")
    cost_list: list[dict[str, Any]] = []
    policies: list[tuple[str, float, Any]] = []
    for model in MODEL_ORDER:
        if model == "lgbm_conformal":
            continue
        policies.append((model, config.service_level, model))
    for level in SERVICE_LEVELS:
        policies.append(("lgbm_conformal", level, "lgbm_conformal"))
    policies.append((ABLATION_POLICY, config.service_level, ABLATION_POLICY))
    replay_units: dict[tuple[str, float], np.ndarray] = {}
    for policy, level, kind in policies:
        total = np.zeros((panel.n_series, 5), dtype=np.int64)
        for origin in origins:
            cut = cutoffs[origin]

            def windows_for(
                j: int, kind: str = kind, origin: int = origin, cut: CutoffResult = cut
            ) -> WindowModel:
                if kind == "lgbm_conformal":
                    return ConformalWindows(cut.raw[:, j], cut.windows)
                if kind == ABLATION_POLICY:
                    return ConformalWindows(cut.raw[:, j], cut.windows_observed)
                return NormalApproxWindows(forecasts[kind][origin][:, j])

            total += replay_policy(panel, latent, origin, windows_for, level, config.replay_days)
        replay_units[(policy, level)] = total
        cost_list.extend(cost_rows(panel, policy, level, total))
    as_simulated = np.zeros((panel.n_series, 5), dtype=np.int64)
    for origin in origins:
        window = slice(origin + 1, origin + 1 + config.replay_days)
        demand = latent[window].sum(axis=0)
        sold = panel.sales[window].sum(axis=0).astype(np.int64)
        as_simulated += np.column_stack(
            [
                demand,
                sold,
                demand - sold,
                panel.waste[window].sum(axis=0),
                panel.received[window].sum(axis=0),
            ]
        )
    cost_list.extend(cost_rows(panel, "as_simulated_store_heuristic", None, as_simulated))
    costs = pd.DataFrame(cost_list)

    window_coverage = window_total_coverage(panel, latent, cutoffs, forecasts, origins, config)
    offsets = pd.DataFrame(
        [
            {
                "origin_date": panel.date_at(o).isoformat(),
                "horizon_day": h,
                "quantile": q,
                "scaled_offset": round(float(cutoffs[o].daily.offsets[h, i]), 6),
                "n_scores": int(cutoffs[o].daily.counts[h]),
            }
            for o in origins
            for h in range(1, config.long_horizon + 1)
            for i, q in enumerate(QUANTILES)
        ]
    )

    explainability = production_explainability(con, panel, production, config, dataset)
    runtime = round(time.perf_counter() - started, 1)
    metrics = build_metrics(
        config,
        dataset,
        panel,
        origins,
        long_origins,
        cutoffs,
        production,
        summaries,
        costs,
        ets_diag,
        window_coverage,
        runtime,
    )
    return ForecastOutputs(
        config=config,
        dataset=dataset,
        panel=panel,
        origins=origins,
        long_origins=long_origins,
        cutoffs=cutoffs,
        forecasts=forecasts,
        production=production,
        metrics=metrics,
        segments=pd.DataFrame(segment_list),
        costs=costs,
        offsets=offsets,
        explainability=explainability,
        runtime_seconds=runtime,
    )


def window_total_coverage(
    panel: Panel,
    latent: np.ndarray,
    cutoffs: dict[int, CutoffResult],
    forecasts: dict[str, dict[int, np.ndarray]],
    origins: list[int],
    config: ForecastConfig,
) -> dict[str, Any]:
    """Coverage of the p90 of 7-day window totals (the quantity the reorder policy uses).

    Windows start on each item's delivery day (offset lead + 1). Scored against latent
    demand (diagnostic, simulation ground truth) and against censoring-adjusted observed
    totals (what a real business could measure).
    """
    length = config.explain_horizon
    results: dict[str, dict[str, list[bool]]] = {}
    for origin in origins:
        cut = cutoffs[origin]
        for j in range(panel.n_series):
            start = int(panel.series.at[j, "lead_time_days"]) + 1
            first, last = origin + start, origin + start + length - 1
            if last > panel.last_index:
                continue
            latent_total = latent[first : last + 1, j].sum()
            adjusted_total = (
                panel.sales[first : last + 1, j] + panel.est_lost[first : last + 1, j]
            ).sum()
            providers = {
                "lgbm_conformal_window": ConformalWindows(cut.raw[:, j], cut.windows),
                "lgbm_raw_normal_sum": NormalApproxWindows(cut.raw[:, j]),
                "lgbm_error_buffer_normal_sum": NormalApproxWindows(cut.error_buffer[:, j]),
                "auto_ets_normal_sum": NormalApproxWindows(forecasts["auto_ets"][origin][:, j]),
                "seasonal_naive_normal_sum": NormalApproxWindows(
                    forecasts["seasonal_naive"][origin][:, j]
                ),
            }
            for name, provider in providers.items():
                p90 = provider.window(start, length).quantile(0.9)
                bucket = results.setdefault(name, {"latent": [], "adjusted": []})
                bucket["latent"].append(latent_total <= p90)
                bucket["adjusted"].append(adjusted_total <= p90)
    return {
        "window_days": length,
        "window_start": "delivery day (lead_time_days + 1)",
        "target_pct": 90.0,
        "methods": {
            name: {
                "n_windows": len(v["latent"]),
                "coverage_p90_vs_latent_pct": round(100.0 * float(np.mean(v["latent"])), 3),
                "coverage_p90_vs_adjusted_observed_pct": round(
                    100.0 * float(np.mean(v["adjusted"])), 3
                ),
            }
            for name, v in results.items()
        },
    }


def _records(frame: pd.DataFrame) -> list[dict[str, Any]]:
    """DataFrame rows as JSON-safe dicts (missing values become null, never NaN)."""
    return frame.astype(object).where(frame.notna(), None).to_dict(orient="records")


def _environment() -> dict[str, str]:
    import lightgbm
    import statsmodels

    return {
        "python": platform.python_version(),
        "platform": platform.platform(terse=True),
        "numpy": np.__version__,
        "pandas": pd.__version__,
        "duckdb": duckdb.__version__,
        "statsmodels": statsmodels.__version__,
        "lightgbm": lightgbm.__version__,
    }


def build_metrics(
    config: ForecastConfig,
    dataset: dict[str, Any],
    panel: Panel,
    origins: list[int],
    long_origins: list[int],
    cutoffs: dict[int, CutoffResult],
    production: CutoffResult,
    summaries: dict[str, list[dict[str, Any]]],
    costs: pd.DataFrame,
    ets_diag: EtsDiagnostics,
    window_coverage: dict[str, Any],
    runtime: float,
) -> dict[str, Any]:
    all_costs = costs[costs["segment"] == "all"]

    def business_cost(model: str) -> dict[str, int]:
        row = all_costs[
            (all_costs["policy"] == model) & (all_costs["service_level"] == config.service_level)
        ].iloc[0]
        return {
            "stockout": int(row["stockout_cost_idr"]),
            "waste": int(row["waste_cost_idr"]),
            "total": int(row["total_cost_idr"]),
        }

    primary = {row["model_name"]: row for row in summaries["h14"]}
    models = [
        {
            "model_name": m,
            "label": MODEL_LABELS[m],
            "interval_method": INTERVAL_METHODS[m],
            "mase": primary[m]["mase"],
            "wape_pct": primary[m]["wape_pct"],
            "bias_pct": primary[m]["bias_pct"],
            "pinball_p90": primary[m]["pinball_p90"],
            "coverage_p90_pct": primary[m]["coverage_p90_pct"],
            "interval_coverage_p10_p90_pct": primary[m]["interval_coverage_p10_p90_pct"],
            "business_cost_idr": business_cost(m),
        }
        for m in MODEL_ORDER
    ]
    as_of = dataset["business_as_of_date"]
    label_end = production.label_end
    return {
        "schema_version": "1.0",
        "generated_at": datetime.now(UTC).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "generator": GENERATOR,
        "forecaster_version": FORECASTER_VERSION,
        "is_simulated": True,
        "disclaimer": DISCLAIMER,
        "config_fingerprint": config.fingerprint(dataset),
        "dataset": {**dataset, "n_series": panel.n_series},
        "environment": _environment(),
        "backtest_design": {
            "method": "rolling-origin evaluation",
            "origins": [panel.date_at(o).isoformat() for o in origins],
            "origin_spacing_days": config.origin_spacing,
            "test_horizon_days": config.test_horizon,
            "long_horizon_variant": {
                "horizon_days": config.long_horizon,
                "origins": [panel.date_at(o).isoformat() for o in long_origins],
            },
            "calibration_window_days": config.calibration_days,
            "split_rule": "train on targets <= origin - calibration_window_days; calibrate on "
            "the next calibration_window_days; test from origin + 1. Features use data <= "
            "each forecast's own origin.",
            "training_origin_stride_days": config.train_stride,
            "training_rows_per_origin": {
                panel.date_at(o).isoformat(): cutoffs[o].training_rows for o in origins
            },
            "censored_training_rows_dropped_per_origin": {
                panel.date_at(o).isoformat(): cutoffs[o].censored_training_rows for o in origins
            },
            "evaluation_target": "observed sales on non-stockout days (stockout days are "
            "censored and excluded; the exclusion is reported per model)",
            "mase_scale": "in-sample seasonal-naive (lag 7) MAE per series up to each origin",
            "lightgbm": asdict(config.lgbm),
            "autoets": {
                "candidates": ["ANN", "ANA", "AAdA"],
                "selection": "lowest AICc",
                "fit_window_days": config.ets_window,
                **ets_diag.as_dict(),
            },
        },
        "coverage_definitions": {
            "coverage_p90_pct": "share of actuals <= p90 (one-sided, target 90)",
            "interval_coverage_p10_p90_pct": "share of actuals inside [p10, p90] (nominal 80)",
            "coverage_p90_vs_latent_pct": "DIAGNOSTIC: share of simulated latent demand "
            "<= p90 over all days, stockouts included (simulation ground truth)",
        },
        "primary_variant": "h14",
        "models": models,
        "variants": {
            variant: {
                "origins": [
                    panel.date_at(o).isoformat()
                    for o in (origins if variant == "h14" else long_origins)
                ],
                "horizon_days": config.test_horizon if variant == "h14" else config.long_horizon,
                "models": rows,
            }
            for variant, rows in summaries.items()
        },
        "window_total_coverage": window_coverage,
        "cost_simulation": {
            "label": "EVALUATION ONLY: reorder policies replayed against the simulator's latent "
            "demand (sim_diagnostics). A real business cannot observe latent demand.",
            "costing": "stockout = lost units x (selling_price - unit_cost); waste = expired "
            "units x unit_cost; holding cost out of scope",
            "replay": {
                "days_per_origin": config.replay_days,
                "origins": [panel.date_at(o).isoformat() for o in origins],
                "perishables": "daily review, each order covers the next day (horizon 1)",
                "non_perishables": "weekly review on the branch ordering weekday, horizon 7",
                "policy": "API_CONTRACT §2.2 with each model's own window-total quantiles",
                "baseline_window_totals": "sum of daily p50 +/- z x sigma, days independent",
                "lgbm_conformal_window_totals": "split-conformal on censoring-adjusted totals",
                "initial_state": "closing stock at the origin (perishable lots assumed to "
                "have shelf_life_days - 1 days left) plus deliveries already scheduled for "
                "the first lead_time_days",
                "terminal_inventory": "not costed",
            },
            "service_level": config.service_level,
            "results": _records(costs[costs["segment"] == "all"]),
            "ablation": {
                "policy": ABLATION_POLICY,
                "meaning": "conformal window totals calibrated on observed (censored) sales "
                "instead of censoring-adjusted totals",
            },
            "reference": {
                "policy": "as_simulated_store_heuristic",
                "meaning": "what the simulator's built-in ordering heuristic produced on the "
                "same days (different starting rules; context only, not a model)",
            },
        },
        "production": {
            "run_id": production_run_id(dataset),
            "model_name": "lgbm_conformal",
            "business_as_of_date": as_of,
            "train_end_date": panel.date_at(production.origin).isoformat(),
            "calibration_window": {
                "start": panel.date_at(label_end + 1).isoformat(),
                "end": panel.date_at(production.origin).isoformat(),
            },
            "training_rows": production.training_rows,
        },
        "artifacts": [
            "metrics.json",
            "backtest_segments.csv",
            "cost_simulation.csv",
            "conformal_offsets.csv",
            "explainability.json",
        ],
        "runtime_seconds": runtime,
    }


# ---------------------------------------------------------------------------
# Writing results
# ---------------------------------------------------------------------------
def _forecast_rows(
    panel: Panel,
    run_id: str,
    model: str,
    origin: int,
    quantiles: np.ndarray,
    max_target: int | None,
) -> pd.DataFrame:
    k_max = quantiles.shape[0]
    h_idx, s_idx = np.meshgrid(np.arange(k_max), np.arange(panel.n_series), indexing="ij")
    h_idx, s_idx = h_idx.ravel(), s_idx.ravel()
    keep = np.ones(len(h_idx), bool) if max_target is None else origin + 1 + h_idx <= max_target
    h_idx, s_idx = h_idx[keep], s_idx[keep]
    origin_date = pd.Timestamp(panel.date_at(origin))
    values = np.round(quantiles[h_idx, s_idx], 4)
    return pd.DataFrame(
        {
            "run_id": run_id,
            "model_name": model,
            "branch_id": panel.series["branch_id"].to_numpy()[s_idx],
            "sku_id": panel.series["sku_id"].to_numpy()[s_idx],
            "origin_date": origin_date,
            "target_date": origin_date + pd.to_timedelta(h_idx + 1, unit="D"),
            "horizon_day": h_idx + 1,
            "p10": values[:, 0],
            "p50": values[:, 1],
            "p90": values[:, 2],
        }
    )


def write_database(db_path: Path, outputs: ForecastOutputs) -> int:
    """Replace every forecast run in one transaction; returns the number of forecast rows."""
    panel = outputs.panel
    runs = []
    frames = []
    for origin in outputs.origins:
        cut = outputs.cutoffs[origin]
        run_id = f"backtest-{panel.date_at(origin):%Y%m%d}"
        variants = ["h14"] + (["h30"] if origin in outputs.long_origins else [])
        runs.append(
            {
                "run_id": run_id,
                "run_kind": "backtest",
                "train_end_date": panel.date_at(origin),
                "calibration_start": panel.date_at(cut.label_end + 1),
                "calibration_end": panel.date_at(origin),
                "params_json": json.dumps(
                    {
                        "variants": variants,
                        "training_label_end": panel.date_at(cut.label_end).isoformat(),
                        "is_simulated": True,
                        "config_fingerprint": outputs.metrics["config_fingerprint"],
                    }
                ),
            }
        )
        for model in MODEL_ORDER:
            frames.append(
                _forecast_rows(
                    panel,
                    run_id,
                    model,
                    origin,
                    outputs.forecasts[model][origin],
                    panel.last_index,
                )
            )
    production = outputs.production
    run_id = production_run_id(outputs.dataset)
    runs.append(
        {
            "run_id": run_id,
            "run_kind": "production",
            "train_end_date": panel.date_at(production.origin),
            "calibration_start": panel.date_at(production.label_end + 1),
            "calibration_end": panel.date_at(production.origin),
            "params_json": json.dumps(
                {
                    "model_name": "lgbm_conformal",
                    "interval_method": "split_conformal",
                    "is_simulated": True,
                    "config_fingerprint": outputs.metrics["config_fingerprint"],
                    "daily_offsets": np.round(production.daily.offsets[1:], 6).tolist(),
                    "window_calibration": production.windows.to_json(),
                }
            ),
        }
    )
    frames.append(
        _forecast_rows(panel, run_id, "lgbm_quantile_raw", production.origin, production.raw, None)
    )
    frames.append(
        _forecast_rows(
            panel, run_id, "lgbm_conformal", production.origin, production.conformal, None
        )
    )
    forecasts = pd.concat(frames, ignore_index=True)
    runs_frame = pd.DataFrame(runs)

    con = duckdb.connect(str(db_path))
    try:
        in_use = con.execute(
            "SELECT DISTINCT forecast_run_id FROM purchase_orders "
            "WHERE forecast_run_id IS NOT NULL ORDER BY 1"
        ).fetchall()
        if in_use:
            raise ForecastRunInUseError(
                f"purchase orders reference forecast runs {[r[0] for r in in_use]}; "
                "rebuild the demo database first: python -m data.data_pipeline"
            )
        con.register("runs_frame", runs_frame)
        con.register("forecast_frame", forecasts)
        con.execute("BEGIN TRANSACTION")
        try:
            con.execute("DELETE FROM forecasts")
            con.execute("DELETE FROM forecast_runs")
            con.execute(
                """
                INSERT INTO forecast_runs (run_id, run_kind, train_end_date, calibration_start,
                                           calibration_end, params_json)
                SELECT run_id, run_kind, train_end_date, calibration_start, calibration_end,
                       CAST(params_json AS JSON)
                FROM runs_frame
                """
            )
            con.execute(
                """
                INSERT INTO forecasts (run_id, model_name, branch_id, sku_id, origin_date,
                                       target_date, horizon_day, p10, p50, p90)
                SELECT run_id, model_name, branch_id, sku_id, CAST(origin_date AS DATE),
                       CAST(target_date AS DATE), horizon_day, p10, p50, p90
                FROM forecast_frame
                """
            )
            con.execute("COMMIT")
        except Exception:
            con.execute("ROLLBACK")
            raise
    finally:
        con.close()
    return len(forecasts)


def _json(payload: dict[str, Any]) -> str:
    """Strict JSON: NaN or infinity raise instead of producing invalid JSON."""
    return json.dumps(payload, indent=2, ensure_ascii=False, allow_nan=False) + "\n"


def _atomic_write(path: Path, text: str) -> None:
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(text, encoding="utf-8")
    os.replace(tmp, path)


def write_artifacts(artifacts_dir: Path, outputs: ForecastOutputs) -> list[Path]:
    artifacts_dir.mkdir(parents=True, exist_ok=True)
    written = []
    files = {
        "metrics.json": _json(outputs.metrics),
        "explainability.json": _json(outputs.explainability),
        "backtest_segments.csv": outputs.segments.to_csv(index=False),
        "cost_simulation.csv": outputs.costs.to_csv(index=False),
        "conformal_offsets.csv": outputs.offsets.to_csv(index=False),
    }
    for name, text in files.items():
        path = artifacts_dir / name
        _atomic_write(path, text)
        written.append(path)
    return written


def is_current(db_path: Path, artifacts_dir: Path, config: ForecastConfig) -> bool:
    """True when the DB and metrics.json already hold a run with this exact configuration."""
    metrics_path = artifacts_dir / "metrics.json"
    if not (db_path.exists() and metrics_path.exists()):
        return False
    con = duckdb.connect(str(db_path), read_only=True)
    try:
        dataset = dataset_identity(con)
        row = con.execute(
            "SELECT json_extract_string(params_json, '$.config_fingerprint') "
            "FROM forecast_runs WHERE run_id = ?",
            [production_run_id(dataset)],
        ).fetchone()
    finally:
        con.close()
    expected = config.fingerprint(dataset)
    recorded = json.loads(metrics_path.read_text(encoding="utf-8")).get("config_fingerprint")
    return row is not None and row[0] == expected and recorded == expected


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Backtest, calibrate and forecast (simulated).")
    parser.add_argument("--db", type=Path, default=None, help="DuckDB file (default: env/backend)")
    parser.add_argument(
        "--artifacts-dir", type=Path, default=None, help="default: env or backend/artifacts"
    )
    parser.add_argument("--workers", type=int, default=None, help="AutoETS worker processes")
    parser.add_argument(
        "--if-missing", action="store_true", help="skip when this configuration already ran"
    )
    load_local_env()
    args = parser.parse_args(argv)
    logging.basicConfig(
        level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s"
    )
    db_path = args.db or default_db_path()
    artifacts_dir = args.artifacts_dir or default_artifacts_dir()
    if not db_path.exists():
        LOG.error("Database %s not found. Build it first: python -m data.data_pipeline", db_path)
        return 2
    config = ForecastConfig() if args.workers is None else ForecastConfig(workers=args.workers)
    try:
        require_lightgbm()
    except LightGBMUnavailableError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 3
    if args.if_missing and is_current(db_path, artifacts_dir, config):
        LOG.info("Forecasts for this configuration already exist in %s; nothing to do.", db_path)
        return 0
    con = duckdb.connect(str(db_path), read_only=True)
    try:
        outputs = run_forecasting(con, config)
    finally:
        con.close()
    rows = write_database(db_path, outputs)
    written = write_artifacts(artifacts_dir, outputs)
    conformal = next(m for m in outputs.metrics["models"] if m["model_name"] == "lgbm_conformal")
    LOG.info(
        "Done in %.1fs (SIMULATED data): %s forecast rows; lgbm_conformal backtest p90 "
        "coverage %.2f%%, WAPE %.2f%%. Artifacts: %s",
        outputs.runtime_seconds,
        rows,
        conformal["coverage_p90_pct"],
        conformal["wape_pct"],
        ", ".join(p.name for p in written),
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())


__all__ = [
    "ForecastConfig",
    "ForecastOutputs",
    "ForecastRunInUseError",
    "load_latent_demand",
    "main",
    "run_forecasting",
    "write_artifacts",
    "write_database",
]
