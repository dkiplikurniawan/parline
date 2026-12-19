"""Split-conformal calibration for daily quantiles and for multi-day demand totals.

Both calibrations use a dedicated window that sits between the training data and the test
window: the model never trains on it and the test window is never used to calibrate.

* Daily: for each horizon ``h`` and quantile level ``tau`` the score is the scaled residual
  ``(y - q_tau) / scale`` on non-stockout calibration days. The calibrated quantile is
  ``q_tau + delta * scale`` where ``delta`` is the finite-sample conformal quantile of the
  scores (one-sided, so p90 targets "actual <= p90 in at least 90 % of days").
* Window totals (used by the reorder policy): quantiles do not add, so totals are calibrated
  directly. The score is ``(Y_w - M_w) / sigma_w`` where ``M_w`` sums raw daily p50 and
  ``sigma_w`` comes from the raw daily p10-p90 spread. ``Y_w`` is observed sales plus the
  observable-only lost-sales estimate on stockout days (``v_daily_inventory_metrics``), so
  censored days do not drag the totals down.
"""

from __future__ import annotations

import math
from dataclasses import dataclass
from statistics import NormalDist
from typing import Any

import numpy as np

from data.forecast_models import QUANTILES, finalize_quantiles

WINDOW_LEVELS = (0.05, 0.10, 0.20, 0.30, 0.40, 0.50, 0.60, 0.70, 0.80, 0.85, 0.90, 0.95, 0.98)
SPREAD_DIVISOR = 2.0 * NormalDist().inv_cdf(0.9)  # p90 - p10 of a normal = 2.5631 sigma
MIN_WINDOW_SIGMA = 0.5


def conformal_quantile(scores: np.ndarray, level: float) -> float:
    """Finite-sample split-conformal quantile of ``scores`` at ``level``.

    Upper levels (>= 0.5) use the ceil((n + 1) * level)-th smallest score, which guarantees
    P(score_new <= q) >= level. Lower levels use the floor((n + 1) * level)-th smallest,
    which guarantees P(score_new < q) <= level.
    """
    if not 0.0 < level < 1.0:
        raise ValueError(f"level must be in (0, 1), got {level}")
    values = np.sort(np.asarray(scores, dtype=np.float64))
    values = values[np.isfinite(values)]
    n = len(values)
    rank = math.ceil((n + 1) * level) if level >= 0.5 else math.floor((n + 1) * level)
    if rank < 1 or rank > n:
        raise ValueError(
            f"{n} calibration scores are too few for a conformal quantile at level {level}"
        )
    return float(values[rank - 1])


# ---------------------------------------------------------------------------
# Daily quantiles
# ---------------------------------------------------------------------------
@dataclass(frozen=True)
class DailyCalibration:
    offsets: np.ndarray  # (max_horizon + 1, 3); row h holds the scaled shift per quantile
    counts: np.ndarray  # (max_horizon + 1,) calibration scores per horizon

    def apply(self, raw: np.ndarray, scale: np.ndarray, horizon: np.ndarray) -> np.ndarray:
        if horizon.max() >= len(self.offsets):
            raise ValueError("horizon outside the calibrated range")
        return finalize_quantiles(raw + self.offsets[horizon] * scale[:, None])


def calibrate_daily(
    actual: np.ndarray,
    censored: np.ndarray,
    raw: np.ndarray,
    scale: np.ndarray,
    horizon: np.ndarray,
    max_horizon: int,
) -> DailyCalibration:
    """Per-horizon conformal shifts from calibration rows (stockout days excluded)."""
    offsets = np.full((max_horizon + 1, len(QUANTILES)), np.nan)
    counts = np.zeros(max_horizon + 1, dtype=np.int64)
    scores = (actual[:, None] - raw) / scale[:, None]
    for h in range(1, max_horizon + 1):
        rows = (horizon == h) & ~censored
        counts[h] = int(rows.sum())
        for column, level in enumerate(QUANTILES):
            offsets[h, column] = conformal_quantile(scores[rows, column], level)
    return DailyCalibration(offsets=offsets, counts=counts)


# ---------------------------------------------------------------------------
# Window totals
# ---------------------------------------------------------------------------
@dataclass(frozen=True)
class WindowCalibration:
    """Conformal quantiles of normalised window-total scores, keyed by (start, length)."""

    levels: tuple[float, ...]
    min_sigma: float
    table: dict[tuple[int, int], np.ndarray]
    counts: dict[tuple[int, int], int]

    def scores_for(self, start: int, length: int) -> np.ndarray:
        try:
            return self.table[(start, length)]
        except KeyError:
            raise KeyError(
                f"no window calibration for start offset {start}, length {length}"
            ) from None

    def to_json(self) -> dict[str, Any]:
        return {
            "levels": list(self.levels),
            "min_sigma": self.min_sigma,
            "spread_divisor": SPREAD_DIVISOR,
            "windows": [
                {
                    "start": start,
                    "length": length,
                    "n_scores": self.counts[(start, length)],
                    "score_quantiles": [round(float(v), 6) for v in values],
                }
                for (start, length), values in sorted(self.table.items())
            ],
        }

    @classmethod
    def from_json(cls, payload: dict[str, Any]) -> WindowCalibration:
        table = {
            (int(w["start"]), int(w["length"])): np.asarray(w["score_quantiles"], dtype=float)
            for w in payload["windows"]
        }
        counts = {
            (int(w["start"]), int(w["length"])): int(w["n_scores"]) for w in payload["windows"]
        }
        return cls(tuple(payload["levels"]), float(payload["min_sigma"]), table, counts)


def window_moments(raw_daily: np.ndarray, start: int, length: int) -> tuple[float, float]:
    """Sum of raw p50 and the independence-based sigma for offsets start..start+length-1."""
    block = raw_daily[start - 1 : start - 1 + length]
    if start < 1 or len(block) != length:
        raise ValueError(
            f"forecast covers {len(raw_daily)} days; window {start}..{start + length - 1} "
            "is outside it"
        )
    spread = (block[:, 2] - block[:, 0]) / SPREAD_DIVISOR
    return float(block[:, 1].sum()), float(np.sqrt(np.sum(spread**2)))


def calibrate_windows(
    raw: np.ndarray,
    actual: np.ndarray,
    starts: range,
    max_length: int,
    levels: tuple[float, ...] = WINDOW_LEVELS,
    min_sigma: float = MIN_WINDOW_SIGMA,
) -> WindowCalibration:
    """Calibrate window totals.

    ``raw``: raw daily quantiles at calibration origins, shape ``(origins, K, series, 3)``
    for offsets 1..K. ``actual``: matching targets ``(origins, K, series)``, NaN where the
    target day is after the calibration window (those windows are skipped).
    """
    n_origins, k_max, n_series, _ = raw.shape
    zeros = np.zeros((n_origins, 1, n_series))
    spread = (raw[..., 2] - raw[..., 0]) / SPREAD_DIVISOR
    cum_m = np.concatenate([zeros, np.cumsum(raw[..., 1], axis=1)], axis=1)
    cum_v = np.concatenate([zeros, np.cumsum(spread**2, axis=1)], axis=1)
    cum_y = np.concatenate([zeros, np.cumsum(actual, axis=1)], axis=1)  # NaN propagates
    table: dict[tuple[int, int], np.ndarray] = {}
    counts: dict[tuple[int, int], int] = {}
    for start in starts:
        for length in range(1, max_length + 1):
            end = start + length - 1
            if end > k_max:
                break
            total = cum_y[:, end] - cum_y[:, start - 1]
            known = np.isfinite(total)
            mean = cum_m[:, end] - cum_m[:, start - 1]
            variance = np.clip(cum_v[:, end] - cum_v[:, start - 1], 0.0, None)
            sigma = np.maximum(np.sqrt(variance), min_sigma)
            scores = ((total - mean) / sigma)[known]
            values = np.array([conformal_quantile(scores, level) for level in levels])
            table[(start, length)] = np.maximum.accumulate(values)
            counts[(start, length)] = int(known.sum())
    return WindowCalibration(tuple(levels), min_sigma, table, counts)
