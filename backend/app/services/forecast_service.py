"""Production forecasts, inventory status, recommendations and branch risk.

Implements API_CONTRACT §2.1 (inventory status), §2.2 (reorder policy, via data.reorder)
and §3.6 (recommendations). The production run written by ``data/forecasting.py`` holds
raw and conformal daily quantiles per series plus the window-total calibration table in
``forecast_runs.params_json``. All numbers come from SIMULATED data.
"""

from __future__ import annotations

import json
import threading
from dataclasses import dataclass
from datetime import date, timedelta
from typing import Any

import duckdb
import numpy as np

from app.artifacts import ArtifactStore
from app.errors import ApiError
from data.conformal import WindowCalibration
from data.forecast_models import Z_90
from data.reorder import (
    ConformalWindows,
    DemandContext,
    DemandDistribution,
    ItemState,
    NormalApproxWindows,
    WindowDay,
    WindowModel,
    demand_context,
    explain,
    recommend_order,
)

STATUS_ORDER = {"critical": 0, "low": 1, "overstock": 2, "healthy": 3}
STATUS_DEMAND_DAYS = 7
HISTORY_DAYS = 84
CHART_HISTORY_DAYS = 28
MIN_DAILY_DEMAND = 0.1
EXCESS_COVER_DAYS = 45.0
EXPIRING_SOON_DAYS = 2


@dataclass(frozen=True)
class ProductionRun:
    run_id: str
    origin: date  # last observed day (train_end_date)
    calibration_start: date
    calibration_end: date
    interval_method: str
    windows: WindowCalibration

    @property
    def as_of(self) -> date:
        return self.origin + timedelta(days=1)


@dataclass(frozen=True)
class SeriesForecast:
    raw: np.ndarray  # (K, 3) offsets 1..K from the origin
    conformal: np.ndarray


class ForecastStore:
    """Caches the parsed production run; it only changes when forecasting.py runs again."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._runs: dict[tuple[str, str], ProductionRun] = {}
        self._series: dict[tuple[str, str], dict[str, SeriesForecast]] = {}

    def production_run(self, con: duckdb.DuckDBPyConnection) -> ProductionRun | None:
        row = con.execute(
            """
            SELECT run_id, CAST(created_at AS VARCHAR), train_end_date, calibration_start,
                   calibration_end, params_json
            FROM forecast_runs
            WHERE run_kind = 'production'
            ORDER BY train_end_date DESC, created_at DESC
            LIMIT 1
            """
        ).fetchone()
        if row is None:
            return None
        key = (row[0], row[1])
        with self._lock:
            cached = self._runs.get(key)
            if cached is None:
                params = json.loads(row[5])
                cached = ProductionRun(
                    run_id=row[0],
                    origin=row[2],
                    calibration_start=row[3],
                    calibration_end=row[4],
                    interval_method=params.get("interval_method", "split_conformal"),
                    windows=WindowCalibration.from_json(params["window_calibration"]),
                )
                self._runs = {key: cached}
                self._series = {}
            return cached

    def branch_series(
        self, con: duckdb.DuckDBPyConnection, run: ProductionRun, branch_id: str
    ) -> dict[str, SeriesForecast]:
        key = (run.run_id, branch_id)
        with self._lock:
            if key in self._series:
                return self._series[key]
        frame = con.execute(
            """
            SELECT sku_id, model_name, horizon_day, p10, p50, p90
            FROM forecasts
            WHERE run_id = ? AND branch_id = ?
              AND model_name IN ('lgbm_quantile_raw', 'lgbm_conformal')
            ORDER BY sku_id, model_name, horizon_day
            """,
            [run.run_id, branch_id],
        ).df()
        series: dict[str, SeriesForecast] = {}
        for sku_id, group in frame.groupby("sku_id", sort=True):
            parts = {
                model: block[["p10", "p50", "p90"]].to_numpy(float)
                for model, block in group.groupby("model_name")
            }
            if set(parts) != {"lgbm_quantile_raw", "lgbm_conformal"}:
                raise ApiError(503, "FORECASTS_UNAVAILABLE", [{"field": "sku_id", "issue": sku_id}])
            series[str(sku_id)] = SeriesForecast(
                raw=parts["lgbm_quantile_raw"], conformal=parts["lgbm_conformal"]
            )
        with self._lock:
            self._series[key] = series
        return series


# ---------------------------------------------------------------------------
# Branch item state (inventory + demand)
# ---------------------------------------------------------------------------
@dataclass
class BranchItem:
    sku_id: str
    name: str
    category: str
    unit: str
    barcode: str
    is_perishable: bool
    shelf_life_days: int
    lead_time_days: int
    min_order_qty: int
    unit_cost: int
    selling_price: int
    on_hand_qty: int
    on_order_qty: int
    version: int
    earliest_expiry_date: date | None
    expiring_soon_qty: int
    updated_at: Any
    windows: WindowModel
    daily: np.ndarray  # (K, 3) daily quantiles shown to users
    avg_daily_demand: float

    def state(self) -> ItemState:
        return ItemState(
            is_perishable=self.is_perishable,
            shelf_life_days=self.shelf_life_days,
            lead_time_days=self.lead_time_days,
            min_order_qty=self.min_order_qty,
            unit_cost=self.unit_cost,
            selling_price=self.selling_price,
            on_hand_qty=self.on_hand_qty,
            on_order_qty=self.on_order_qty,
        )


def business_dates(con: duckdb.DuckDBPyConnection) -> tuple[date, date]:
    """(history_end_date, business_as_of_date) from data_provenance."""
    row = con.execute(
        "SELECT history_end_date, business_as_of_date FROM data_provenance"
    ).fetchone()
    if row is None:
        raise RuntimeError("data_provenance is empty; rebuild the database")
    return row[0], row[1]


def _history_fallback(
    con: duckdb.DuckDBPyConnection, branch_id: str, history_end: date, horizon: int = 30
) -> dict[str, np.ndarray]:
    """Daily quantiles from the last 28 non-stockout days (used without a production run)."""
    rows = con.execute(
        """
        SELECT sku_id,
               AVG(observed_sales_qty) FILTER (WHERE NOT stockout_flag),
               STDDEV_SAMP(observed_sales_qty) FILTER (WHERE NOT stockout_flag),
               AVG(observed_sales_qty)
        FROM daily_sales
        WHERE branch_id = ? AND sale_date BETWEEN ? AND ?
        GROUP BY sku_id
        """,
        [branch_id, history_end - timedelta(days=27), history_end],
    ).fetchall()
    out = {}
    for sku_id, mean, sd, raw_mean in rows:
        mean = float(mean if mean is not None else raw_mean)
        sd = float(sd or 0.0)
        out[sku_id] = np.tile([max(0.0, mean - Z_90 * sd), mean, mean + Z_90 * sd], (horizon, 1))
    return out


def load_branch_items(
    con: duckdb.DuckDBPyConnection,
    store: ForecastStore,
    branch_id: str,
    require_forecasts: bool,
) -> tuple[list[BranchItem], ProductionRun | None, str]:
    """Every SKU of a branch with stock state and its demand model.

    Returns ``(items, production_run, demand_source)``. Without a production run the
    demand model falls back to recent history, unless ``require_forecasts`` is set.
    """
    run = store.production_run(con)
    if run is None and require_forecasts:
        raise ApiError(503, "FORECASTS_UNAVAILABLE")
    history_end, _ = business_dates(con)
    rows = con.execute(
        """
        SELECT s.sku_id, s.name, s.category, s.unit, s.is_perishable, s.shelf_life_days,
               s.lead_time_days, s.min_order_qty, s.unit_cost, s.selling_price,
               i.on_hand_qty, i.on_order_qty, i.version, i.earliest_expiry_date,
               i.expiring_soon_qty, i.updated_at, s.barcode
        FROM skus AS s
        JOIN inventory_snapshots AS i ON i.sku_id = s.sku_id AND i.branch_id = ?
        ORDER BY s.sku_id
        """,
        [branch_id],
    ).fetchall()
    series = store.branch_series(con, run, branch_id) if run is not None else {}
    fallback = None if run is not None else _history_fallback(con, branch_id, history_end)
    items = []
    for row in rows:
        sku_id = row[0]
        if run is not None:
            forecast = series.get(sku_id)
            if forecast is None:
                raise ApiError(503, "FORECASTS_UNAVAILABLE", [{"field": "sku_id", "issue": sku_id}])
            windows: WindowModel = ConformalWindows(forecast.raw, run.windows)
            daily = forecast.conformal
        else:
            daily = fallback[sku_id]
            windows = NormalApproxWindows(daily)
        items.append(
            BranchItem(
                sku_id=sku_id,
                name=row[1],
                category=row[2],
                unit=row[3],
                barcode=row[16],
                is_perishable=bool(row[4]),
                shelf_life_days=int(row[5]),
                lead_time_days=int(row[6]),
                min_order_qty=int(row[7]),
                unit_cost=int(row[8]),
                selling_price=int(row[9]),
                on_hand_qty=int(row[10]),
                on_order_qty=int(row[11]),
                version=int(row[12]),
                earliest_expiry_date=row[13],
                expiring_soon_qty=int(row[14]),
                updated_at=row[15],
                windows=windows,
                daily=daily,
                avg_daily_demand=float(daily[:STATUS_DEMAND_DAYS, 1].mean()),
            )
        )
    return items, run, ("forecast" if run is not None else "history_fallback")


def inventory_status(item: BranchItem) -> tuple[str, str, float]:
    """API_CONTRACT §2.1. Returns ``(status, status_reason_code, days_of_cover)``."""
    d = item.avg_daily_demand
    cover = item.on_hand_qty / max(d, MIN_DAILY_DEMAND)
    safety = 1 if item.is_perishable else 3
    lead = item.lead_time_days
    if item.on_hand_qty == 0:
        return "critical", "OUT_OF_STOCK", 0.0
    if cover < lead:
        return "critical", "COVER_BELOW_LEAD_TIME", cover
    if cover < lead + safety:
        return "low", "COVER_BELOW_SAFETY", cover
    if item.is_perishable:
        if item.on_hand_qty > d * item.shelf_life_days:
            return "overstock", "SELL_THROUGH_EXCEEDS_SHELF_LIFE", cover
        if item.expiring_soon_qty > d * EXPIRING_SOON_DAYS:
            return "overstock", "EXPIRING_SOON", cover
    elif cover > EXCESS_COVER_DAYS:
        return "overstock", "EXCESS_COVER", cover
    return "healthy", "OK", cover


def branch_risk(items: list[BranchItem]) -> tuple[int, int]:
    """(stockout_risk_idr, expiry_risk_idr) for a branch (API_CONTRACT §3.3).

    Stockout: expected lost margin over each SKU's lead time from current on-hand stock.
    Expiry: expected waste cost of units expiring within 48 h that will not sell first.
    """
    stockout = expiry = 0.0
    for item in items:
        lead_demand = item.windows.window(1, item.lead_time_days)
        margin = item.selling_price - item.unit_cost
        stockout += lead_demand.expected_shortfall(item.on_hand_qty) * margin
        if item.is_perishable and item.expiring_soon_qty > 0:
            two_days: DemandDistribution = item.windows.window(1, EXPIRING_SOON_DAYS)
            expiry += two_days.expected_leftover(item.expiring_soon_qty) * item.unit_cost
    return round(stockout), round(expiry)


# ---------------------------------------------------------------------------
# Recommendations (API_CONTRACT §3.6)
# ---------------------------------------------------------------------------
def _calendar(con: duckdb.DuckDBPyConnection, first: date, days: int) -> list[dict[str, Any]]:
    rows = con.execute(
        """
        SELECT cal_date, day_of_week, is_payday, is_holiday, holiday_name,
               COALESCE(season_label, 'none')
        FROM calendar_days
        WHERE cal_date BETWEEN ? AND ?
        ORDER BY cal_date
        """,
        [first, first + timedelta(days=days - 1)],
    ).fetchall()
    if len(rows) != days:
        raise RuntimeError("calendar_days does not cover the forecast horizon")
    keys = ("date", "day_of_week", "is_payday", "is_holiday", "holiday_name", "season")
    return [dict(zip(keys, row, strict=True)) for row in rows]


def _history(
    con: duckdb.DuckDBPyConnection, branch_id: str, history_end: date
) -> dict[str, dict[str, np.ndarray]]:
    frame = con.execute(
        """
        SELECT d.sku_id, d.sale_date, d.observed_sales_qty, d.stockout_flag, c.day_of_week,
               c.is_payday
        FROM daily_sales AS d
        JOIN calendar_days AS c ON c.cal_date = d.sale_date
        WHERE d.branch_id = ? AND d.sale_date BETWEEN ? AND ?
        ORDER BY d.sku_id, d.sale_date
        """,
        [branch_id, history_end - timedelta(days=HISTORY_DAYS - 1), history_end],
    ).df()
    out = {}
    for sku_id, group in frame.groupby("sku_id", sort=True):
        out[str(sku_id)] = {
            "date": group["sale_date"].dt.date.to_numpy(),
            "sales": group["observed_sales_qty"].to_numpy(float),
            "stockout": group["stockout_flag"].to_numpy(bool),
            "day_of_week": group["day_of_week"].to_numpy(int),
            "is_payday": group["is_payday"].to_numpy(bool),
        }
    return out


def _demand_context(past: dict[str, np.ndarray]) -> DemandContext:
    return demand_context(past["sales"], past["stockout"], past["day_of_week"], past["is_payday"])


def _window_days(
    item: BranchItem, horizon_calendar: list[dict[str, Any]], horizon_days: int
) -> list[WindowDay]:
    """Calendar facts of the days an order placed today covers (from its arrival day)."""
    start = item.lead_time_days + 1
    return [
        WindowDay(
            day_of_week=int(day["day_of_week"]),
            is_payday=bool(day["is_payday"]),
            is_holiday=bool(day["is_holiday"]),
            season=str(day["season"]),
            holiday_name=day["holiday_name"],
            p50=float(item.daily[offset - 1, 1]),
        )
        for offset, day in enumerate(horizon_calendar, start=1)
        if start <= offset < start + horizon_days
    ]


def explanation_contexts(
    con: duckdb.DuckDBPyConnection, branch_id: str, items: list[BranchItem], horizon_days: int
) -> dict[str, tuple[DemandContext, list[WindowDay]]]:
    """Per SKU: the history summary and covered calendar days that explanations use.

    The same inputs :func:`recommendations` passes to ``explain``.
    """
    history_end, as_of = business_dates(con)
    horizon_calendar = _calendar(con, as_of, 30)
    history = _history(con, branch_id, history_end)
    return {
        item.sku_id: (
            _demand_context(history[item.sku_id]),
            _window_days(item, horizon_calendar, horizon_days),
        )
        for item in items
    }


def model_block(run: ProductionRun, artifacts: ArtifactStore) -> dict[str, Any]:
    metrics = artifacts.metrics()
    conformal = None
    if metrics is not None:
        conformal = next(
            (m for m in metrics.get("models", []) if m.get("model_name") == "lgbm_conformal"),
            None,
        )
    return {
        "model_name": "lgbm_conformal",
        "run_id": run.run_id,
        "interval_method": run.interval_method,
        "calibration_window": {"start": run.calibration_start, "end": run.calibration_end},
        "backtest": {
            "coverage_p90_pct": conformal["coverage_p90_pct"] if conformal else None,
            "wape_pct": conformal["wape_pct"] if conformal else None,
            "source": "backend/artifacts/metrics.json",
        },
    }


def recommendations(
    con: duckdb.DuckDBPyConnection,
    store: ForecastStore,
    artifacts: ArtifactStore,
    *,
    branch_id: str,
    horizon_days: int,
    service_level: float,
    sku_ids: set[str] | None,
    statuses: set[str] | None,
    include_daily: bool,
    include_history: bool,
    language: str,
) -> dict[str, Any]:
    items, run, _ = load_branch_items(con, store, branch_id, require_forecasts=True)
    assert run is not None  # require_forecasts guarantees it
    history_end, as_of = business_dates(con)
    if run.as_of != as_of:
        raise ApiError(503, "FORECASTS_UNAVAILABLE", [{"field": "run_id", "issue": "stale"}])
    if sku_ids is not None:
        known = {item.sku_id for item in items}
        unknown = sorted(sku_ids - known)
        if unknown:
            raise ApiError(404, "NOT_FOUND", [{"field": "sku_id", "issue": s} for s in unknown])
        items = [item for item in items if item.sku_id in sku_ids]
    horizon_calendar = _calendar(con, as_of, 30)
    history = _history(con, branch_id, history_end)

    results = []
    for item in items:
        status, _, _ = inventory_status(item)
        if statuses and status not in statuses:
            continue
        state = item.state()
        decision = recommend_order(state, item.windows, horizon_days, service_level)
        past = history[item.sku_id]
        context = _demand_context(past)
        window_days = _window_days(item, horizon_calendar, horizon_days)
        entry: dict[str, Any] = {
            "sku_id": item.sku_id,
            "name": item.name,
            "category": item.category,
            "is_perishable": item.is_perishable,
            "shelf_life_days": item.shelf_life_days,
            "lead_time_days": item.lead_time_days,
            "min_order_qty": item.min_order_qty,
            "on_hand_qty": item.on_hand_qty,
            "on_order_qty": item.on_order_qty,
            "inventory_status": status,
            "demand": decision.demand_summary(),
            "recommended_order_qty": decision.order_qty,
            "cost_estimate": {
                "order_value_idr": decision.order_value_idr,
                "expected_stockout_cost_idr": decision.expected_stockout_cost_idr,
                "expected_waste_cost_idr": decision.expected_waste_cost_idr,
            },
            "explainability": explain(
                item=state,
                decision=decision,
                context=context,
                window_days=window_days,
                language=language,
            ),
            # Internal: the shelf-life cap, used by po_service for ABOVE_SHELF_LIFE_CAP
            # warnings. Not part of the response model, so it is never serialised.
            "_cap": decision.cap,
        }
        if include_daily:
            last_offset = item.lead_time_days + horizon_days
            entry["daily"] = [
                {
                    "date": horizon_calendar[offset - 1]["date"],
                    "p10": round(float(item.daily[offset - 1, 0]), 2),
                    "p50": round(float(item.daily[offset - 1, 1]), 2),
                    "p90": round(float(item.daily[offset - 1, 2]), 2),
                }
                for offset in range(1, last_offset + 1)
            ]
        if include_history:
            entry["history"] = [
                {"date": d, "observed_sales_qty": int(q), "stockout_flag": bool(s)}
                for d, q, s in zip(
                    past["date"][-CHART_HISTORY_DAYS:],
                    past["sales"][-CHART_HISTORY_DAYS:],
                    past["stockout"][-CHART_HISTORY_DAYS:],
                    strict=True,
                )
            ]
        results.append(entry)

    results.sort(key=lambda r: (STATUS_ORDER[r["inventory_status"]], r["sku_id"]))
    return {
        "branch_id": branch_id,
        "as_of": as_of,
        "horizon_days": horizon_days,
        "service_level": service_level,
        "is_simulated": True,
        "model": model_block(run, artifacts),
        "items": results,
    }
