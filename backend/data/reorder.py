"""Reorder policy, expected-cost estimates and "Why this number?" explanations.

Implements API_CONTRACT §2.2. Shared by ``forecasting.py`` (backtest cost replay and the
explainability artifact) and the API's forecast service, so both use one definition.

Timing convention (days are offsets from the forecast origin, the last observed day):
an order decided on offset ``k`` arrives on offset ``k + L``. Demand on offsets
``k .. k + L - 1`` is the lead-time demand; the coverage window is the ``H`` days from the
arrival day. For a live recommendation ``k = 1`` (the business date).
"""

from __future__ import annotations

import math
from dataclasses import dataclass
from functools import cached_property
from statistics import NormalDist
from typing import Any, Protocol

import numpy as np

from data.conformal import (
    SPREAD_DIVISOR,
    WINDOW_LEVELS,
    WindowCalibration,
    window_moments,
)

SERVICE_LEVELS = (0.80, 0.85, 0.90, 0.95)
DEFAULT_SERVICE_LEVEL = 0.90
GRID_POINTS = 1000
TREND_BAND_PCT = 5.0
_U_GRID = (np.arange(GRID_POINTS) + 0.5) / GRID_POINTS
_Z_LEVELS = np.array([NormalDist().inv_cdf(level) for level in WINDOW_LEVELS])


# ---------------------------------------------------------------------------
# Predictive distributions of window totals
# ---------------------------------------------------------------------------
@dataclass(frozen=True)
class DemandDistribution:
    """Piecewise-linear quantile function through calibrated quantiles of a window total."""

    levels: np.ndarray
    values: np.ndarray

    def __post_init__(self) -> None:
        if len(self.levels) != len(self.values) or len(self.levels) < 2:
            raise ValueError("levels and values must have the same length (>= 2)")
        if np.any(np.diff(self.values) < -1e-9):
            raise ValueError("quantile values must be non-decreasing")

    def _quantile_function(self, u: np.ndarray) -> np.ndarray:
        levels, values = self.levels, self.values
        out = np.interp(u, levels, values)
        below, above = u < levels[0], u > levels[-1]
        slope_low = (values[1] - values[0]) / (levels[1] - levels[0])
        slope_high = (values[-1] - values[-2]) / (levels[-1] - levels[-2])
        out[below] = values[0] - slope_low * (levels[0] - u[below])
        out[above] = values[-1] + slope_high * (u[above] - levels[-1])
        return np.clip(out, 0.0, None)

    @cached_property
    def _grid(self) -> np.ndarray:
        return self._quantile_function(_U_GRID)

    def quantile(self, level: float) -> float:
        return float(self._quantile_function(np.array([level], dtype=float))[0])

    def expected_shortfall(self, stock: float) -> float:
        """E[max(D - stock, 0)]: expected unmet demand."""
        return float(np.mean(np.clip(self._grid - stock, 0.0, None)))

    def expected_leftover(self, stock: float) -> float:
        """E[max(stock - D, 0)]: expected unsold units."""
        return float(np.mean(np.clip(stock - self._grid, 0.0, None)))


class WindowModel(Protocol):
    def window(self, start: int, length: int) -> DemandDistribution: ...


class NormalApproxWindows:
    """Uncalibrated window totals: sum of daily p50 +/- z * sigma, days assumed independent.

    This is the common shortcut that the conformal window calibration is compared against.
    """

    def __init__(self, daily: np.ndarray) -> None:
        self.daily = np.asarray(daily, dtype=float)

    def window(self, start: int, length: int) -> DemandDistribution:
        mean, sigma = window_moments(self.daily, start, length)
        values = np.clip(mean + _Z_LEVELS * sigma, 0.0, None)
        return DemandDistribution(np.asarray(WINDOW_LEVELS), np.maximum.accumulate(values))


class ConformalWindows:
    """Window totals from raw daily quantiles plus split-conformal window calibration."""

    def __init__(self, raw_daily: np.ndarray, calibration: WindowCalibration) -> None:
        self.raw_daily = np.asarray(raw_daily, dtype=float)
        self.calibration = calibration

    def window(self, start: int, length: int) -> DemandDistribution:
        mean, sigma = window_moments(self.raw_daily, start, length)
        scores = self.calibration.scores_for(start, length)
        values = np.clip(mean + scores * max(sigma, self.calibration.min_sigma), 0.0, None)
        return DemandDistribution(
            np.asarray(self.calibration.levels), np.maximum.accumulate(values)
        )


# ---------------------------------------------------------------------------
# Reorder policy (API_CONTRACT §2.2)
# ---------------------------------------------------------------------------
@dataclass(frozen=True)
class ItemState:
    is_perishable: bool
    shelf_life_days: int
    lead_time_days: int
    min_order_qty: int
    unit_cost: int
    selling_price: int
    on_hand_qty: int
    on_order_qty: int


@dataclass(frozen=True)
class ReorderDecision:
    horizon_days: int
    service_level: float
    lead_time_p50: float
    projected_stock: float  # P
    need: float  # Q_sl of the window total
    raw_qty: float
    cap: float | None  # perishables only
    capped_units: int  # whole units after the cap, before MOQ rounding
    order_qty: int
    waste_cap_applied: bool
    rounded_down_for_cap: bool
    demand_window: DemandDistribution
    shelf_window: DemandDistribution | None
    expected_stockout_cost_idr: int | None
    expected_waste_cost_idr: int | None
    order_value_idr: int

    @property
    def moq_changed_qty(self) -> bool:
        return self.order_qty != self.capped_units

    def demand_summary(self) -> dict[str, float]:
        return {
            "p10": round(self.demand_window.quantile(0.1), 1),
            "p50": round(self.demand_window.quantile(0.5), 1),
            "p90": round(self.demand_window.quantile(0.9), 1),
        }


def recommend_order(
    item: ItemState,
    windows: WindowModel,
    horizon_days: int,
    service_level: float = DEFAULT_SERVICE_LEVEL,
    decision_offset: int = 1,
    with_costs: bool = True,
) -> ReorderDecision:
    if not 1 <= horizon_days <= 14:
        raise ValueError("horizon_days must be between 1 and 14")
    if not 0.5 <= service_level < 1.0:
        raise ValueError("service_level must be in [0.5, 1)")
    if item.min_order_qty < 1:
        raise ValueError("min_order_qty must be >= 1")
    lead = item.lead_time_days
    lead_p50 = windows.window(decision_offset, lead).quantile(0.5) if lead > 0 else 0.0
    projected = max(0.0, item.on_hand_qty + item.on_order_qty - lead_p50)
    arrival = decision_offset + lead
    demand_window = windows.window(arrival, horizon_days)
    need = demand_window.quantile(service_level)
    raw = max(0.0, need - projected)

    cap: float | None = None
    shelf_window: DemandDistribution | None = None
    qty = raw
    if item.is_perishable:
        shelf_window = windows.window(arrival, item.shelf_life_days)
        cap = max(0.0, shelf_window.quantile(0.5) - projected)
        qty = min(raw, cap)
    waste_cap_applied = cap is not None and raw > cap + 1e-9

    units = math.floor(qty + 0.5)
    if cap is not None:
        units = min(units, math.floor(cap + 1e-9))
    moq = item.min_order_qty
    order = 0 if units <= 0 else math.ceil(units / moq) * moq
    rounded_down = False
    if cap is not None and order > cap + 1e-9:
        order = math.floor(cap / moq + 1e-9) * moq
        rounded_down = True

    stockout_cost = waste_cost = None
    if with_costs:
        position = projected + order
        margin = item.selling_price - item.unit_cost
        # A perishable order can only serve its shelf life: when H > S, later days are served
        # by later deliveries, so its stockout risk is measured over the S-day window.
        served = (
            shelf_window
            if shelf_window is not None and item.shelf_life_days < horizon_days
            else demand_window
        )
        stockout_cost = round(served.expected_shortfall(position) * margin)
        waste_cost = (
            round(shelf_window.expected_leftover(position) * item.unit_cost)
            if shelf_window is not None
            else 0
        )
    return ReorderDecision(
        horizon_days=horizon_days,
        service_level=service_level,
        lead_time_p50=lead_p50,
        projected_stock=projected,
        need=need,
        raw_qty=raw,
        cap=cap,
        capped_units=max(units, 0),
        order_qty=int(order),
        waste_cap_applied=bool(waste_cap_applied),
        rounded_down_for_cap=rounded_down,
        demand_window=demand_window,
        shelf_window=shelf_window,
        expected_stockout_cost_idr=stockout_cost,
        expected_waste_cost_idr=waste_cost,
        order_value_idr=int(order * item.unit_cost),
    )


# ---------------------------------------------------------------------------
# Explainability ("Why this number?")
# ---------------------------------------------------------------------------
@dataclass(frozen=True)
class DemandContext:
    """Observable history facts for one series at the forecast origin."""

    baseline_avg: float  # mean daily sales, last 28 days, stockout days excluded
    prior_avg: float | None  # same, days 29-56 before the origin
    stockout_days_28: int
    weekday_index: dict[int, float]  # ISO weekday -> mean / overall mean, last 56 days
    payday_lift_pct: float | None  # payday vs other days, last 84 days


@dataclass(frozen=True)
class WindowDay:
    day_of_week: int
    is_payday: bool
    is_holiday: bool
    season: str  # "none" or a season label
    holiday_name: str | None
    p50: float  # daily demand forecast for this day


def _mean(values: np.ndarray) -> float | None:
    return float(values.mean()) if len(values) else None


def demand_context(
    sales: np.ndarray,
    stockout: np.ndarray,
    day_of_week: np.ndarray,
    is_payday: np.ndarray,
) -> DemandContext:
    """Summarise history arrays that END at the origin (index -1 is the origin day)."""
    sales = np.asarray(sales, dtype=float)
    ok = ~np.asarray(stockout, dtype=bool)
    recent = sales[-28:][ok[-28:]]
    prior = sales[-56:-28][ok[-56:-28]] if len(sales) >= 56 else np.array([])
    baseline = _mean(recent)
    if baseline is None:  # sold out every day: fall back to the censored mean (a lower bound)
        baseline = float(sales[-28:].mean())
    last56, ok56, dow56 = sales[-56:], ok[-56:], np.asarray(day_of_week)[-56:]
    overall = _mean(last56[ok56])
    weekday_index = {}
    for dow in range(1, 8):
        mean_dow = _mean(last56[ok56 & (dow56 == dow)])
        weekday_index[dow] = mean_dow / overall if (mean_dow is not None and overall) else 1.0
    last84, ok84, pay84 = sales[-84:], ok[-84:], np.asarray(is_payday, dtype=bool)[-84:]
    payday_mean = _mean(last84[ok84 & pay84])
    other_mean = _mean(last84[ok84 & ~pay84])
    payday_lift = (
        (payday_mean / other_mean - 1.0) * 100.0 if payday_mean is not None and other_mean else None
    )
    return DemandContext(
        baseline_avg=baseline,
        prior_avg=_mean(prior),
        stockout_days_28=int((~ok[-28:]).sum()),
        weekday_index=weekday_index,
        payday_lift_pct=payday_lift,
    )


SEASON_LABELS = {
    "en": {
        "ramadan": "Ramadan",
        "pre_lebaran": "pre-Lebaran",
        "lebaran_week": "Lebaran week",
        "year_end": "year-end season",
        "school_break": "school break",
    },
    "id": {
        "ramadan": "Ramadan",
        "pre_lebaran": "menjelang Lebaran",
        "lebaran_week": "pekan Lebaran",
        "year_end": "musim akhir tahun",
        "school_break": "libur sekolah",
    },
}

MESSAGES = {
    "en": {
        "ON_HAND_COVERS": "Stock on hand and on order ({position_qty}) already covers the "
        "expected need of {need_qty}, so no order is needed.",
        "WASTE_CAP": "Capped at {capped_qty} so stock sells before its {shelf_life_days}-day "
        "shelf life ends.",
        "MOQ_ROUNDING_UP": "Rounded up from {from_qty} to {order_qty} to match the minimum "
        "order of {min_order_qty}.",
        "MOQ_ROUNDING_DOWN": "Rounded down from {from_qty} to {order_qty}: another minimum "
        "order of {min_order_qty} would break the shelf-life cap.",
        "PAYDAY_WINDOW": "{days_in_horizon} of the {horizon_days} days this order covers fall "
        "in the payday window (25th–2nd).",
        "HOLIDAY_IN_HORIZON": "{days_in_horizon} of the {horizon_days} days this order covers "
        "fall in a holiday or seasonal period ({label}).",
        "TREND_UP": "Sales are {change_pct}% higher than the previous 4 weeks.",
        "TREND_DOWN": "Sales are {change_pct}% lower than the previous 4 weeks.",
        "WEEKDAY_MIX_UP": "The days this order covers are busier weekdays than average "
        "({weekday_lift_pct}%).",
        "WEEKDAY_MIX_DOWN": "The days this order covers are quieter weekdays than average "
        "({weekday_lift_pct}%).",
        "RECENT_STOCKOUTS": "Sold out on {stockout_days} of the last 28 days, so recorded "
        "sales understate demand.",
        "SERVICE_LEVEL": "The {service_level_pct}% service level plans for {need_qty} units "
        "of demand.",
        "BASELINE": "Typical sales of {baseline_avg} per day drive the number.",
    },
    "id": {
        "ON_HAND_COVERS": "Stok di toko dan yang sedang dipesan ({position_qty}) sudah "
        "menutup perkiraan kebutuhan {need_qty}, jadi tidak perlu memesan.",
        "WASTE_CAP": "Dibatasi {capped_qty} agar stok terjual sebelum masa simpan "
        "{shelf_life_days} hari berakhir.",
        "MOQ_ROUNDING_UP": "Dibulatkan naik dari {from_qty} ke {order_qty} sesuai minimum "
        "order {min_order_qty}.",
        "MOQ_ROUNDING_DOWN": "Dibulatkan turun dari {from_qty} ke {order_qty}: tambahan satu "
        "minimum order {min_order_qty} akan melewati batas masa simpan.",
        "PAYDAY_WINDOW": "{days_in_horizon} dari {horizon_days} hari yang ditutup pesanan ini "
        "masuk periode gajian (tanggal 25–2).",
        "HOLIDAY_IN_HORIZON": "{days_in_horizon} dari {horizon_days} hari yang ditutup "
        "pesanan ini jatuh pada hari libur atau musim khusus ({label}).",
        "TREND_UP": "Penjualan {change_pct}% lebih tinggi dibanding 4 minggu sebelumnya.",
        "TREND_DOWN": "Penjualan {change_pct}% lebih rendah dibanding 4 minggu sebelumnya.",
        "WEEKDAY_MIX_UP": "Hari-hari yang ditutup pesanan ini lebih ramai dari rata-rata "
        "({weekday_lift_pct}%).",
        "WEEKDAY_MIX_DOWN": "Hari-hari yang ditutup pesanan ini lebih sepi dari rata-rata "
        "({weekday_lift_pct}%).",
        "RECENT_STOCKOUTS": "Stok habis pada {stockout_days} dari 28 hari terakhir, sehingga "
        "penjualan tercatat lebih rendah dari permintaan sebenarnya.",
        "SERVICE_LEVEL": "Tingkat layanan {service_level_pct}% merencanakan permintaan "
        "{need_qty} unit.",
        "BASELINE": "Rata-rata penjualan {baseline_avg} per hari menjadi dasar angka ini.",
    },
}
REASON_CODES = (
    "BASELINE",
    "WEEKDAY_MIX",
    "PAYDAY_WINDOW",
    "HOLIDAY_IN_HORIZON",
    "TREND_UP",
    "TREND_DOWN",
    "RECENT_STOCKOUTS",
    "ON_HAND_COVERS",
    "WASTE_CAP",
    "MOQ_ROUNDING",
    "SERVICE_LEVEL",
)


def format_number(value: float, language: str) -> str:
    """Whole numbers without decimals, otherwise one decimal (comma in Indonesian)."""
    rounded = round(float(value), 1)
    text = f"{rounded:.0f}" if abs(rounded - round(rounded)) < 1e-9 else f"{rounded:.1f}"
    return text.replace(".", ",") if language == "id" else text


def _signed(value: float, language: str) -> str:
    text = format_number(abs(value), language)
    return f"+{text}" if value >= 0 else f"-{text}"


@dataclass(frozen=True)
class Reason:
    """One "Why this number?" entry before it is rendered for a language."""

    code: str
    message_key: str
    params: dict[str, Any]
    impact: float
    message_args: dict[str, str]

    def message(self, language: str) -> str:
        return MESSAGES[language][self.message_key].format(**self.message_args)


@dataclass(frozen=True)
class DemandDrivers:
    """The stock-independent part of an explanation.

    Everything here depends only on the forecast, the history and the calendar, never on stock
    on hand or on order, so the Flutter mock can reuse it while stock changes.
    """

    baseline_avg: float
    weekday_lift_pct: float
    flag: str  # holiday_or_payday_flag
    trend_direction: str
    drivers: list[Reason]  # ranked: impact descending, then code
    baseline: Reason  # the fallback when neither decision reasons nor drivers apply


def _trend(context: DemandContext) -> tuple[str, float]:
    if not context.prior_avg:
        return "flat", 0.0
    change = (context.baseline_avg / context.prior_avg - 1.0) * 100.0
    if change > TREND_BAND_PCT:
        return "up", change
    if change < -TREND_BAND_PCT:
        return "down", change
    return "flat", change


def _check_language(language: str) -> None:
    if language not in MESSAGES:
        raise ValueError(f"unsupported language {language!r}")


def decision_reasons(
    *, item: ItemState, decision: ReorderDecision, language: str = "en"
) -> list[Reason]:
    """Reasons that come from the order decision itself, in contract order (stock-dependent).

    Ported to Dart for the Flutter mock (``mobile/lib/core/network/reorder_engine.dart``);
    ``app.mock_inputs`` exports parity cases that keep both implementations identical.
    """
    _check_language(language)

    def fmt(value: float) -> str:
        return format_number(value, language)

    decisions: list[Reason] = []
    need_units = round(decision.need)
    if decision.order_qty == 0 and decision.raw_qty <= 0:
        position = item.on_hand_qty + item.on_order_qty
        decisions.append(
            Reason(
                "ON_HAND_COVERS",
                "ON_HAND_COVERS",
                {"position_qty": position, "need_qty": need_units},
                1e6,
                {"position_qty": fmt(position), "need_qty": fmt(need_units)},
            )
        )
    if decision.waste_cap_applied:
        uncapped = round(decision.raw_qty)
        decisions.append(
            Reason(
                "WASTE_CAP",
                "WASTE_CAP",
                {
                    "uncapped_qty": uncapped,
                    "capped_qty": decision.order_qty,
                    "shelf_life_days": item.shelf_life_days,
                },
                1e5,
                {
                    "capped_qty": fmt(decision.order_qty),
                    "shelf_life_days": fmt(item.shelf_life_days),
                },
            )
        )
    if decision.moq_changed_qty and decision.capped_units > 0:
        delta = abs(decision.order_qty - decision.capped_units)
        if decision.rounded_down_for_cap or delta >= max(1, 0.25 * decision.capped_units):
            key = "MOQ_ROUNDING_DOWN" if decision.rounded_down_for_cap else "MOQ_ROUNDING_UP"
            decisions.append(
                Reason(
                    "MOQ_ROUNDING",
                    key,
                    {
                        "from_qty": decision.capped_units,
                        "order_qty": decision.order_qty,
                        "min_order_qty": item.min_order_qty,
                    },
                    1e4,
                    {
                        "from_qty": fmt(decision.capped_units),
                        "order_qty": fmt(decision.order_qty),
                        "min_order_qty": fmt(item.min_order_qty),
                    },
                )
            )
    return decisions


def demand_drivers(
    *,
    decision: ReorderDecision,
    context: DemandContext,
    window_days: list[WindowDay],
    language: str = "en",
) -> DemandDrivers:
    """Demand drivers of an explanation, ranked by impact (stock-independent).

    ``decision`` supplies only stock-independent fields: the horizon, the service level and the
    demand window with its need quantile.
    """
    _check_language(language)
    if len(window_days) != decision.horizon_days:
        raise ValueError("window_days must cover the decision's horizon")
    horizon = decision.horizon_days

    def fmt(value: float) -> str:
        return format_number(value, language)

    weekday_lift = (
        float(np.mean([context.weekday_index.get(d.day_of_week, 1.0) for d in window_days])) - 1.0
    ) * 100.0
    payday_days = sum(d.is_payday for d in window_days)
    event_days = [d for d in window_days if d.is_holiday or d.season != "none"]
    if payday_days and event_days:
        flag = "both"
    elif event_days:
        flag = "holiday"
    elif payday_days:
        flag = "payday"
    else:
        flag = "none"
    direction, change_pct = _trend(context)
    need_units = round(decision.need)

    drivers: list[Reason] = []
    if direction != "flat":
        drivers.append(
            Reason(
                f"TREND_{direction.upper()}",
                f"TREND_{direction.upper()}",
                {"change_pct": round(change_pct, 1)},
                abs(change_pct),
                {"change_pct": fmt(abs(change_pct))},
            )
        )
    if abs(weekday_lift) >= 5.0:
        drivers.append(
            Reason(
                "WEEKDAY_MIX",
                "WEEKDAY_MIX_UP" if weekday_lift > 0 else "WEEKDAY_MIX_DOWN",
                {"weekday_lift_pct": round(weekday_lift, 1)},
                abs(weekday_lift),
                {"weekday_lift_pct": _signed(weekday_lift, language)},
            )
        )
    if payday_days and context.payday_lift_pct is not None and context.payday_lift_pct > 0:
        drivers.append(
            Reason(
                "PAYDAY_WINDOW",
                "PAYDAY_WINDOW",
                {
                    "days_in_horizon": payday_days,
                    "horizon_days": horizon,
                    "payday_lift_pct": round(context.payday_lift_pct, 1),
                },
                context.payday_lift_pct * payday_days / horizon,
                {"days_in_horizon": fmt(payday_days), "horizon_days": fmt(horizon)},
            )
        )
    if event_days:
        lifts = [
            d.p50 / (context.baseline_avg * context.weekday_index.get(d.day_of_week, 1.0)) - 1.0
            for d in event_days
            if context.baseline_avg > 0
        ]
        lift_pct = float(np.mean(lifts)) * 100.0 if lifts else 0.0
        first = event_days[0]
        label_key = first.season if first.season != "none" else None
        label = (
            SEASON_LABELS[language][label_key] if label_key else (first.holiday_name or "holiday")
        )
        drivers.append(
            Reason(
                "HOLIDAY_IN_HORIZON",
                "HOLIDAY_IN_HORIZON",
                {
                    "days_in_horizon": len(event_days),
                    "horizon_days": horizon,
                    "label": label_key or first.holiday_name,
                    "forecast_lift_pct": round(lift_pct, 1),
                },
                abs(lift_pct) * len(event_days) / horizon,
                {
                    "days_in_horizon": fmt(len(event_days)),
                    "horizon_days": fmt(horizon),
                    "label": label,
                },
            )
        )
    if context.stockout_days_28 >= 3:
        drivers.append(
            Reason(
                "RECENT_STOCKOUTS",
                "RECENT_STOCKOUTS",
                {"stockout_days": context.stockout_days_28},
                100.0 * context.stockout_days_28 / 28.0,
                {"stockout_days": fmt(context.stockout_days_28)},
            )
        )
    if abs(decision.service_level - DEFAULT_SERVICE_LEVEL) > 1e-9:
        reference = decision.demand_window.quantile(DEFAULT_SERVICE_LEVEL)
        impact = abs(decision.need - reference) / max(reference, 1.0) * 100.0
        level_pct = round(decision.service_level * 100)
        drivers.append(
            Reason(
                "SERVICE_LEVEL",
                "SERVICE_LEVEL",
                {"service_level": decision.service_level, "need_qty": need_units},
                impact,
                {"service_level_pct": fmt(level_pct), "need_qty": fmt(need_units)},
            )
        )

    return DemandDrivers(
        baseline_avg=round(context.baseline_avg, 1),
        weekday_lift_pct=round(weekday_lift, 1),
        flag=flag,
        trend_direction=direction,
        drivers=sorted(drivers, key=lambda r: (-r.impact, r.code)),
        baseline=Reason(
            "BASELINE",
            "BASELINE",
            {"baseline_avg": round(context.baseline_avg, 1)},
            0.0,
            {"baseline_avg": fmt(context.baseline_avg)},
        ),
    )


def compose_explanation(
    *,
    decisions: list[Reason],
    drivers: DemandDrivers,
    waste_cap_applied: bool,
    language: str,
) -> dict[str, Any]:
    """Decision reasons first (contract order), then drivers by impact; at most 3."""
    ranked = decisions + drivers.drivers or [drivers.baseline]
    return {
        "baseline_avg": drivers.baseline_avg,
        "weekday_lift_pct": drivers.weekday_lift_pct,
        "holiday_or_payday_flag": drivers.flag,
        "trend_direction": drivers.trend_direction,
        "waste_cap_applied": waste_cap_applied,
        "top_reasons": [
            {"code": reason.code, "params": reason.params, "message": reason.message(language)}
            for reason in ranked[:3]
        ],
    }


def explain(
    *,
    item: ItemState,
    decision: ReorderDecision,
    context: DemandContext,
    window_days: list[WindowDay],
    language: str = "en",
) -> dict[str, Any]:
    """Build the explainability object of API_CONTRACT §3.6 (at most 3 reasons)."""
    return compose_explanation(
        decisions=decision_reasons(item=item, decision=decision, language=language),
        drivers=demand_drivers(
            decision=decision, context=context, window_days=window_days, language=language
        ),
        waste_cap_applied=decision.waste_cap_applied,
        language=language,
    )


__all__ = [
    "SERVICE_LEVELS",
    "SPREAD_DIVISOR",
    "ConformalWindows",
    "DemandContext",
    "DemandDistribution",
    "DemandDrivers",
    "ItemState",
    "NormalApproxWindows",
    "Reason",
    "ReorderDecision",
    "WindowDay",
    "compose_explanation",
    "decision_reasons",
    "demand_context",
    "demand_drivers",
    "explain",
    "recommend_order",
]
