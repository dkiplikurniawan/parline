"""Forecast models: seasonal naive, AutoETS (statsmodels) and global LightGBM quantiles.

Every model returns daily ``p10 / p50 / p90`` arrays shaped ``(horizon, series, 3)``.

LightGBM environment guard: LightGBM loads a native library that needs the OpenMP runtime.
When it cannot be loaded, :func:`require_lightgbm` raises :class:`LightGBMUnavailableError`
with the install command for the current platform. No other model is ever substituted.
"""

from __future__ import annotations

import platform
import warnings
from collections import Counter
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass, field
from multiprocessing import get_context
from statistics import NormalDist
from types import ModuleType
from typing import Any

import numpy as np
import pandas as pd

from data.forecast_features import CATEGORICAL_FEATURES, FEATURE_NAMES, Panel

QUANTILES = (0.1, 0.5, 0.9)
Z_90 = NormalDist().inv_cdf(0.9)  # 1.2816: one-sided z for the p10 / p90 error buffer


# ---------------------------------------------------------------------------
# LightGBM environment guard
# ---------------------------------------------------------------------------
class LightGBMUnavailableError(RuntimeError):
    """LightGBM (or its OpenMP runtime) cannot be loaded on this machine."""


def openmp_install_command(system: str | None = None) -> str:
    system = system or platform.system()
    if system == "Darwin":
        return "brew install libomp"
    if system == "Linux":
        return "sudo apt-get install -y libgomp1   # Fedora/RHEL: sudo dnf install -y libgomp"
    return "python -m pip install --force-reinstall lightgbm==4.7.0   # wheel bundles OpenMP"


def lightgbm_guidance(exc: BaseException, system: str | None = None) -> str:
    return (
        f"LightGBM could not be loaded ({type(exc).__name__}: {exc}).\n"
        "LightGBM needs the OpenMP runtime, which is missing or broken on this machine.\n"
        f"Install it, then re-run:\n    {openmp_install_command(system)}\n"
        "ParLine never substitutes another model for LightGBM, so forecasting stops here."
    )


def require_lightgbm() -> ModuleType:
    try:
        import lightgbm
    except (ImportError, OSError) as exc:
        raise LightGBMUnavailableError(lightgbm_guidance(exc)) from exc
    return lightgbm


# ---------------------------------------------------------------------------
# Shared helpers
# ---------------------------------------------------------------------------
def finalize_quantiles(values: np.ndarray) -> np.ndarray:
    """Clip at zero (demand is non-negative) and sort so p10 <= p50 <= p90."""
    return np.sort(np.clip(values, 0.0, None), axis=-1)


# ---------------------------------------------------------------------------
# Seasonal naive
# ---------------------------------------------------------------------------
def seasonal_naive(panel: Panel, origin: int, max_horizon: int, band_weeks: int = 8) -> np.ndarray:
    """Same weekday last week, with an empirical band from recent one-week-ahead errors.

    The band holds the 10th / 90th percentiles of ``y[d] - y[d-7]`` over the last
    ``band_weeks`` weeks (non-stockout targets). It is not calibrated, by design.
    """
    horizons = np.arange(1, max_horizon + 1)
    anchor = origin + horizons - 7 * np.ceil(horizons / 7).astype(np.int64)
    p50 = panel.sales[anchor, :]
    days = np.arange(max(7, origin - 7 * band_weeks + 1), origin + 1)
    residuals = panel.sales[days] - panel.sales[days - 7]
    residuals = np.where(panel.stockout[days], np.nan, residuals)
    # A series that sold out on every recent day has no usable residual: its band is zero.
    has_band = (~np.isnan(residuals)).any(axis=0)
    low = np.zeros(panel.n_series)
    high = np.zeros(panel.n_series)
    if has_band.any():
        low[has_band], high[has_band] = np.nanquantile(residuals[:, has_band], [0.1, 0.9], axis=0)
    stacked = np.stack([p50 + low, p50, p50 + high], axis=-1)
    return finalize_quantiles(stacked)


# ---------------------------------------------------------------------------
# AutoETS
# ---------------------------------------------------------------------------
ETS_CANDIDATES: tuple[tuple[str, dict[str, Any]], ...] = (
    ("ANN", {"trend": None, "seasonal": None}),
    ("ANA", {"trend": None, "seasonal": "add", "seasonal_periods": 7}),
    ("AAdA", {"trend": "add", "damped_trend": True, "seasonal": "add", "seasonal_periods": 7}),
)


@dataclass
class EtsDiagnostics:
    chosen_specs: Counter = field(default_factory=Counter)
    warning_counts: Counter = field(default_factory=Counter)
    failed_candidates: list[str] = field(default_factory=list)

    def as_dict(self) -> dict[str, Any]:
        return {
            "chosen_specs": dict(sorted(self.chosen_specs.items())),
            "warnings_by_category": dict(sorted(self.warning_counts.items())),
            "failed_candidate_fits": len(self.failed_candidates),
            "failed_candidate_examples": self.failed_candidates[:5],
        }


def fit_auto_ets(values: np.ndarray, max_horizon: int) -> tuple[np.ndarray, str, Counter, list]:
    """Fit every candidate, keep the lowest AICc, return ``(max_horizon, 3)`` quantiles.

    Candidate failures are returned (not hidden) and reported in metrics.json. If every
    candidate fails the series cannot be forecast and a RuntimeError is raised.
    """
    from statsmodels.tsa.exponential_smoothing.ets import ETSModel

    series = pd.Series(np.asarray(values, dtype=np.float64), index=pd.RangeIndex(len(values)))
    best_name, best_result = None, None
    warning_counts: Counter = Counter()
    failures: list[str] = []
    for name, spec in ETS_CANDIDATES:
        with warnings.catch_warnings(record=True) as caught:
            warnings.simplefilter("always")
            try:
                result = ETSModel(series, error="add", **spec).fit(disp=False, maxiter=500)
            except (ValueError, np.linalg.LinAlgError) as exc:
                failures.append(f"{name}: {type(exc).__name__}: {exc}")
                continue
        warning_counts.update(type(w.message).__name__ for w in caught)
        if not np.isfinite(result.aicc):
            failures.append(f"{name}: non-finite AICc")
            continue
        if best_result is None or result.aicc < best_result.aicc:
            best_name, best_result = name, result
    if best_result is None:
        raise RuntimeError(f"AutoETS: every candidate failed: {failures}")
    frame = best_result.get_prediction(
        start=len(series), end=len(series) + max_horizon - 1
    ).summary_frame(alpha=0.2)  # 80 % two-sided interval => p10 / p90
    quantiles = np.column_stack([frame["pi_lower"], frame["mean"], frame["pi_upper"]])
    return finalize_quantiles(quantiles), best_name, warning_counts, failures


def _ets_task(args: tuple[np.ndarray, int]) -> tuple[np.ndarray, str, Counter, list]:
    values, max_horizon = args
    return fit_auto_ets(values, max_horizon)


def auto_ets_forecasts(
    panel: Panel,
    origins: list[int],
    max_horizon: int,
    window_days: int,
    workers: int,
) -> tuple[dict[int, np.ndarray], EtsDiagnostics]:
    """AutoETS forecasts for every series at every origin (fitted on the trailing window)."""
    tasks = []
    for origin in origins:
        first = max(0, origin - window_days + 1)
        block = panel.sales[first : origin + 1]
        tasks.extend((block[:, j], max_horizon) for j in range(panel.n_series))
    if workers > 1:
        with ProcessPoolExecutor(max_workers=workers, mp_context=get_context("spawn")) as pool:
            results = list(pool.map(_ets_task, tasks, chunksize=16))
    else:
        results = [_ets_task(task) for task in tasks]

    diagnostics = EtsDiagnostics()
    out: dict[int, np.ndarray] = {}
    for position, origin in enumerate(origins):
        chunk = results[position * panel.n_series : (position + 1) * panel.n_series]
        out[origin] = np.stack([quantiles for quantiles, _, _, _ in chunk], axis=1)
        for _, name, warning_counts, failures in chunk:
            diagnostics.chosen_specs[name] += 1
            diagnostics.warning_counts.update(warning_counts)
            diagnostics.failed_candidates.extend(failures)
    return out, diagnostics


# ---------------------------------------------------------------------------
# LightGBM global quantile regression (direct multi-horizon)
# ---------------------------------------------------------------------------
@dataclass(frozen=True)
class LgbmSettings:
    rounds: int = 300
    learning_rate: float = 0.05
    num_leaves: int = 31
    min_data_in_leaf: int = 200
    feature_fraction: float = 0.8
    bagging_fraction: float = 0.8
    lambda_l2: float = 1.0
    seed: int = 20241201
    threads: int = 0  # 0 = LightGBM default (all cores)

    def params(self, alpha: float) -> dict[str, Any]:
        return {
            "objective": "quantile",
            "alpha": alpha,
            "learning_rate": self.learning_rate,
            "num_leaves": self.num_leaves,
            "min_data_in_leaf": self.min_data_in_leaf,
            "feature_fraction": self.feature_fraction,
            "bagging_fraction": self.bagging_fraction,
            "bagging_freq": 1,
            "lambda_l2": self.lambda_l2,
            "seed": self.seed,
            "deterministic": True,
            "force_col_wise": True,
            "num_threads": self.threads,
            "verbose": -1,
        }


@dataclass
class QuantileBoosters:
    """One LightGBM booster per quantile, trained on targets scaled by the series level."""

    boosters: dict[float, Any]

    def predict_scaled(self, X: np.ndarray) -> np.ndarray:
        return np.column_stack([self.boosters[q].predict(X) for q in QUANTILES])

    def predict(self, X: np.ndarray, scale: np.ndarray) -> np.ndarray:
        """Quantiles in units: quantiles are equivariant to the positive per-row scale."""
        return finalize_quantiles(self.predict_scaled(X) * scale[:, None])


def fit_lgbm_quantiles(
    X: np.ndarray, y_scaled: np.ndarray, settings: LgbmSettings
) -> QuantileBoosters:
    lgb = require_lightgbm()
    dataset = lgb.Dataset(
        X,
        label=y_scaled,
        feature_name=list(FEATURE_NAMES),
        categorical_feature=list(CATEGORICAL_FEATURES),
        free_raw_data=False,
        params={"verbose": -1, "max_bin": 255},
    )
    boosters = {
        alpha: lgb.train(settings.params(alpha), dataset, num_boost_round=settings.rounds)
        for alpha in QUANTILES
    }
    return QuantileBoosters(boosters)
