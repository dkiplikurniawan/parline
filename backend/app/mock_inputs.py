"""Inputs that let the Flutter mock backend recompute restock recommendations without a server.

The API recomputes every recommendation from current stock (API_CONTRACT §2.2), so a count
or an approved order changes the suggested quantity. Mock mode reproduces that in two parts:

* this module exports, per branch and SKU, everything that does NOT depend on stock: the
  calibrated predictive distributions of the windows the policy reads (quantile values at
  ``window_levels``), unit economics, and the ranked demand drivers of the explanation in
  both languages;
* ``mobile/lib/core/network/reorder_engine.dart`` ports the stock-dependent step of
  ``data.reorder`` (``recommend_order``, ``decision_reasons``, the cost estimates) and of
  ``branch_risk``.

:func:`parity_cases` records Python's answers for several stock levels per SKU. The Flutter
test suite must reproduce them, so the two implementations cannot drift apart unnoticed.
The export covers the run's default settings only: horizon 7 days, service level 0.90.
All values come from SIMULATED data.
"""

from __future__ import annotations

import dataclasses
import math
from datetime import date
from typing import Any, Literal

import duckdb
import numpy as np
from pydantic import BaseModel, ConfigDict

from app.services.forecast_service import (
    EXPIRING_SOON_DAYS,
    BranchItem,
    ForecastStore,
    branch_risk,
    business_dates,
    explanation_contexts,
    load_branch_items,
)
from data.reorder import (
    DemandDistribution,
    DemandDrivers,
    Reason,
    decision_reasons,
    demand_drivers,
    explain,
    recommend_order,
)

MOCK_HORIZON_DAYS = 7
MOCK_SERVICE_LEVEL = 0.9
LANGUAGES = ("en", "id")
DISCLAIMER = (
    "Decision inputs for the Flutter mock backend, exported by backend/app/export_fixtures.py "
    "from SIMULATED data for a fictional retail chain."
)


class _Strict(BaseModel):
    model_config = ConfigDict(extra="forbid")


class LocalizedText(_Strict):
    en: str
    id: str


class ReasonTemplate(_Strict):
    code: str
    params: dict[str, Any]
    impact: float
    message: LocalizedText


class ExplanationInputs(_Strict):
    baseline_avg: float
    weekday_lift_pct: float
    holiday_or_payday_flag: Literal["holiday", "payday", "both", "none"]
    trend_direction: Literal["up", "flat", "down"]
    drivers: list[ReasonTemplate]
    baseline_reason: ReasonTemplate


class ItemDecisionInputs(_Strict):
    sku_id: str
    unit_cost: int
    selling_price: int
    lead_window: list[float]  # total demand over the lead time, from today
    demand_window: list[float]  # the horizon the order covers, from its arrival day
    shelf_window: list[float] | None  # perishables: the shelf life from the arrival day
    expiry_window: list[float] | None  # perishables: the next 2 days (branch expiry risk)
    explanation: ExplanationInputs


class MockDecisionInputs(_Strict):
    is_simulated: Literal[True]
    disclaimer: str
    branch_id: str
    run_id: str
    as_of: date
    horizon_days: int
    service_level: float
    window_levels: list[float]
    items: list[ItemDecisionInputs]


def _values(distribution: DemandDistribution, levels: np.ndarray) -> list[float]:
    if not np.array_equal(distribution.levels, levels):
        raise ValueError("every window must use the same quantile levels")
    return [float(v) for v in distribution.values]


def _template(per_language: dict[str, Reason]) -> dict[str, Any]:
    english = per_language["en"]
    for reason in per_language.values():
        if (reason.code, reason.params, reason.impact) != (
            english.code,
            english.params,
            english.impact,
        ):
            raise ValueError(f"{english.code}: reasons differ between languages beyond the text")
    return {
        "code": english.code,
        "params": english.params,
        "impact": english.impact,
        "message": {
            language: reason.message(language) for language, reason in per_language.items()
        },
    }


def _explanation(drivers: dict[str, DemandDrivers]) -> dict[str, Any]:
    english = drivers["en"]
    counts = {len(d.drivers) for d in drivers.values()}
    if len(counts) != 1:
        raise ValueError("driver lists differ between languages")
    return {
        "baseline_avg": english.baseline_avg,
        "weekday_lift_pct": english.weekday_lift_pct,
        "holiday_or_payday_flag": english.flag,
        "trend_direction": english.trend_direction,
        "drivers": [
            _template({language: drivers[language].drivers[i] for language in LANGUAGES})
            for i in range(len(english.drivers))
        ],
        "baseline_reason": _template(
            {language: drivers[language].baseline for language in LANGUAGES}
        ),
    }


def _branch_items(
    con: duckdb.DuckDBPyConnection, store: ForecastStore, branch_id: str
) -> tuple[list[BranchItem], str]:
    items, run, _ = load_branch_items(con, store, branch_id, require_forecasts=True)
    if run is None:  # require_forecasts raises first; kept for the type checker
        raise RuntimeError("no production forecast run")
    for item in items:
        if item.lead_time_days < 1:
            raise ValueError(f"{item.sku_id}: the mock engine needs lead_time_days >= 1")
    return items, run.run_id


def decision_inputs(
    con: duckdb.DuckDBPyConnection, store: ForecastStore, branch_id: str
) -> dict[str, Any]:
    """The stock-independent inputs of every recommendation of one branch (JSON-ready)."""
    items, run_id = _branch_items(con, store, branch_id)
    contexts = explanation_contexts(con, branch_id, items, MOCK_HORIZON_DAYS)
    _, as_of = business_dates(con)
    levels: np.ndarray | None = None
    rows = []
    for item in items:
        decision = recommend_order(
            item.state(), item.windows, MOCK_HORIZON_DAYS, MOCK_SERVICE_LEVEL, with_costs=False
        )
        levels = decision.demand_window.levels if levels is None else levels
        context, window_days = contexts[item.sku_id]
        drivers = {
            language: demand_drivers(
                decision=decision, context=context, window_days=window_days, language=language
            )
            for language in LANGUAGES
        }
        perishable = item.is_perishable
        rows.append(
            {
                "sku_id": item.sku_id,
                "unit_cost": item.unit_cost,
                "selling_price": item.selling_price,
                "lead_window": _values(item.windows.window(1, item.lead_time_days), levels),
                "demand_window": _values(decision.demand_window, levels),
                "shelf_window": (
                    _values(decision.shelf_window, levels)
                    if decision.shelf_window is not None
                    else None
                ),
                "expiry_window": (
                    _values(item.windows.window(1, EXPIRING_SOON_DAYS), levels)
                    if perishable
                    else None
                ),
                "explanation": _explanation(drivers),
            }
        )
    if levels is None:
        raise ValueError(f"{branch_id} has no SKUs")
    payload = {
        "is_simulated": True,
        "disclaimer": DISCLAIMER,
        "branch_id": branch_id,
        "run_id": run_id,
        "as_of": as_of.isoformat(),
        "horizon_days": MOCK_HORIZON_DAYS,
        "service_level": MOCK_SERVICE_LEVEL,
        "window_levels": [float(v) for v in levels],
        "items": rows,
    }
    return MockDecisionInputs.model_validate(payload).model_dump(mode="json")


def _stock_states(item: BranchItem, need: float) -> list[tuple[int, int]]:
    """Stock levels that exercise every branch of the policy: empty, low, current, covered."""
    covered = math.ceil(need) + item.min_order_qty
    on_hand = sorted(
        {0, max(1, math.ceil(need) // 3), item.on_hand_qty // 2, item.on_hand_qty, covered}
    )
    states = [(qty, item.on_order_qty) for qty in on_hand]
    states.append((item.on_hand_qty, item.on_order_qty + 2 * item.min_order_qty))
    return states


def _half_stock(item: BranchItem) -> BranchItem:
    half = item.on_hand_qty // 2
    return dataclasses.replace(
        item, on_hand_qty=half, expiring_soon_qty=min(item.expiring_soon_qty, half)
    )


PARITY_COLUMNS = (
    "sku_id",
    "on_hand_qty",
    "on_order_qty",
    "cap",
    "recommended_order_qty",
    "order_value_idr",
    "expected_stockout_cost_idr",
    "expected_waste_cost_idr",
    "waste_cap_applied",
    "reason_codes",  # top_reasons codes, in order
    "decision_reasons",  # the stock-dependent reasons with params (and messages if recorded)
)


def parity_cases(
    con: duckdb.DuckDBPyConnection,
    store: ForecastStore,
    branch_id: str,
    *,
    with_messages: bool,
) -> dict[str, Any]:
    """Python's recommendations and branch risk for several stock states of one branch.

    Cases are rows in ``PARITY_COLUMNS`` order to keep the file small. Demand-driver reasons
    are copied verbatim from the decision inputs, so only their codes are recorded; message
    texts of decision reasons are recorded when ``with_messages`` is set.
    """
    items, _ = _branch_items(con, store, branch_id)
    contexts = explanation_contexts(con, branch_id, items, MOCK_HORIZON_DAYS)
    cases = []
    for item in items:
        base = recommend_order(
            item.state(), item.windows, MOCK_HORIZON_DAYS, MOCK_SERVICE_LEVEL, with_costs=False
        )
        context, window_days = contexts[item.sku_id]
        for on_hand, on_order in _stock_states(item, base.need):
            state = dataclasses.replace(item, on_hand_qty=on_hand, on_order_qty=on_order).state()
            decision = recommend_order(state, item.windows, MOCK_HORIZON_DAYS, MOCK_SERVICE_LEVEL)
            explanation = explain(
                item=state, decision=decision, context=context, window_days=window_days
            )
            reasons = {
                language: decision_reasons(item=state, decision=decision, language=language)
                for language in LANGUAGES
            }
            recorded = []
            for i, reason in enumerate(reasons["en"]):
                entry: dict[str, Any] = {"code": reason.code, "params": reason.params}
                if with_messages:
                    entry["message"] = {
                        language: reasons[language][i].message(language) for language in LANGUAGES
                    }
                recorded.append(entry)
            cases.append(
                [
                    item.sku_id,
                    on_hand,
                    on_order,
                    decision.cap,
                    decision.order_qty,
                    decision.order_value_idr,
                    decision.expected_stockout_cost_idr,
                    decision.expected_waste_cost_idr,
                    decision.waste_cap_applied,
                    [reason["code"] for reason in explanation["top_reasons"]],
                    recorded,
                ]
            )
    risks = []
    for state, branch_items in (
        ("as_exported", items),
        ("half_stock", [_half_stock(item) for item in items]),
    ):
        stockout, expiry = branch_risk(branch_items)
        risks.append({"state": state, "stockout_risk_idr": stockout, "expiry_risk_idr": expiry})
    return {"branch_id": branch_id, "cases": cases, "branch_risk": risks}
