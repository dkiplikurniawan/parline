"""Forecasting tests: leakage, calibration, reorder policy, cost replay, guard and artifacts.

Tests marked ``slow`` run a small end-to-end backtest with LightGBM. When LightGBM cannot
load they fail with the install guidance (they are never skipped silently).
"""

from __future__ import annotations

import ast
import builtins
import dataclasses
import json
import math
import re
import shutil
from pathlib import Path

import duckdb
import numpy as np
import pytest

from data import forecasting
from data.conformal import (
    WINDOW_LEVELS,
    WindowCalibration,
    calibrate_daily,
    calibrate_windows,
    conformal_quantile,
)
from data.forecast_features import (
    FEATURE_NAMES,
    build_features,
    compute_history,
    load_panel,
    pairs_before,
    pairs_between,
    same_weekday_anchor,
)
from data.forecast_models import (
    LgbmSettings,
    LightGBMUnavailableError,
    openmp_install_command,
    require_lightgbm,
)
from data.paths import DATA_DIR
from data.reorder import (
    MESSAGES,
    REASON_CODES,
    SERVICE_LEVELS,
    DemandContext,
    DemandDistribution,
    ItemState,
    NormalApproxWindows,
    WindowDay,
    explain,
    recommend_order,
)
from data.sql_runner import run_query

SUBSET = tuple(
    (branch, sku)
    for branch in ("BR01", "BR04")
    for sku in (
        "SKU001", "SKU003", "SKU006", "SKU011", "SKU021",
        "SKU026", "SKU030", "SKU031", "SKU040", "SKU045",
    )
)  # fmt: skip
SMALL_CONFIG = forecasting.ForecastConfig(
    n_origins=3,
    train_stride=9,
    lgbm=LgbmSettings(rounds=60, min_data_in_leaf=50, threads=2),
    workers=2,
    series_filter=SUBSET,
)


def _daily(p10: float, p50: float, p90: float, days: int = 30) -> np.ndarray:
    return np.tile([p10, p50, p90], (days, 1)).astype(float)


def _item(**overrides) -> ItemState:
    base = {
        "is_perishable": True,
        "shelf_life_days": 2,
        "lead_time_days": 1,
        "min_order_qty": 6,
        "unit_cost": 9000,
        "selling_price": 18000,
        "on_hand_qty": 0,
        "on_order_qty": 0,
    }
    return ItemState(**{**base, **overrides})


# ---------------------------------------------------------------------------
# Leakage
# ---------------------------------------------------------------------------
@pytest.fixture(scope="module")
def small_panel(db: duckdb.DuckDBPyConnection):
    return load_panel(db, SUBSET)


def test_features_ignore_every_value_after_the_origin(small_panel) -> None:
    panel = small_panel
    origin = panel.last_index - 40
    horizons = np.arange(1, 31)
    origins = np.full(len(horizons), origin)
    original = build_features(panel, compute_history(panel), origins, horizons).X

    rng = np.random.default_rng(7)
    future = slice(origin + 1, None)
    shape = panel.sales[future].shape

    def scramble(values: np.ndarray, new: np.ndarray) -> np.ndarray:
        out = values.copy()
        out[future] = new
        return out

    perturbed = dataclasses.replace(
        panel,
        sales=scramble(panel.sales, rng.integers(0, 500, shape).astype(float)),
        stockout=scramble(panel.stockout, rng.random(shape) < 0.5),
        closing=scramble(panel.closing, rng.integers(0, 500, shape)),
        received=scramble(panel.received, rng.integers(0, 500, shape)),
        waste=scramble(panel.waste, rng.integers(0, 500, shape)),
        est_lost=scramble(panel.est_lost, rng.random(shape) * 50),
    )
    rebuilt = build_features(perturbed, compute_history(perturbed), origins, horizons).X
    np.testing.assert_array_equal(original, rebuilt)

    # The check is sensitive: changing the origin day itself must change the features.
    touched = dataclasses.replace(panel, sales=scramble(panel.sales, panel.sales[future]))
    touched.sales[origin] += 50
    changed = build_features(touched, compute_history(touched), origins, horizons).X
    assert not np.array_equal(original, changed, equal_nan=True)


def test_same_weekday_anchor_is_never_after_the_origin() -> None:
    horizons = np.arange(1, 31)
    anchor = same_weekday_anchor(np.full(30, 100), horizons)
    assert np.all(anchor <= 100) and np.all(anchor > 93)
    assert np.all((100 + horizons - anchor) % 7 == 0)


def test_train_calibration_and_test_targets_are_disjoint() -> None:
    origin, calibration_days = 600, 42
    label_end = origin - calibration_days
    train = pairs_before(label_end, 56, 30, 5)
    calibration = pairs_between(label_end, origin, 30)
    assert (train.sum(axis=1) <= label_end).all()
    targets = calibration.sum(axis=1)
    assert targets.min() == label_end + 1 and targets.max() == origin
    assert calibration[:, 0].min() >= label_end
    assert len(FEATURE_NAMES) == len(set(FEATURE_NAMES))


def _module_strings(path: Path) -> list[tuple[str, str]]:
    """(enclosing function, string constant) for every string literal in a module."""
    tree = ast.parse(path.read_text(encoding="utf-8"))
    found = []
    for node in ast.walk(tree):
        if isinstance(node, ast.FunctionDef):
            for inner in ast.walk(node):
                if isinstance(inner, ast.Constant) and isinstance(inner.value, str):
                    found.append((node.name, inner.value))
    return found


def test_latent_demand_is_read_only_by_the_evaluation_loader() -> None:
    query = re.compile(r"\b(FROM|JOIN)\s+sim_diagnostics\b", re.IGNORECASE)
    for module in ("forecast_features.py", "forecast_models.py", "conformal.py", "reorder.py"):
        assert not query.search((DATA_DIR / module).read_text(encoding="utf-8")), module
    readers = {
        function
        for function, text in _module_strings(DATA_DIR / "forecasting.py")
        if query.search(text)
    }
    assert readers == {"load_latent_demand"}


# ---------------------------------------------------------------------------
# Conformal calibration
# ---------------------------------------------------------------------------
def test_conformal_quantile_uses_the_finite_sample_rank() -> None:
    scores = np.arange(1.0, 10.0)  # n = 9
    assert conformal_quantile(scores, 0.9) == 9.0  # ceil(10 * 0.9) = 9th
    assert conformal_quantile(scores, 0.5) == 5.0  # ceil(10 * 0.5) = 5th
    assert conformal_quantile(scores, 0.1) == 1.0  # floor(10 * 0.1) = 1st
    with pytest.raises(ValueError, match="too few"):
        conformal_quantile(np.arange(5.0), 0.9)


def test_daily_conformal_restores_coverage_on_exchangeable_data() -> None:
    rng = np.random.default_rng(11)
    n_cal, n_test = 4000, 40000
    scale = rng.uniform(1.0, 20.0, n_cal + n_test)
    actual = scale * rng.gamma(4.0, 0.5, n_cal + n_test)
    # Overconfident raw quantiles: far too narrow around the mean.
    mean = scale * 2.0
    raw = np.column_stack([mean * 0.9, mean, mean * 1.1])
    horizon = np.ones(n_cal + n_test, dtype=np.int64)
    censored = np.zeros(n_cal + n_test, dtype=bool)
    cal = slice(0, n_cal)
    calibration = calibrate_daily(
        actual[cal], censored[cal], raw[cal], scale[cal], horizon[cal], max_horizon=1
    )
    test = slice(n_cal, None)
    calibrated = calibration.apply(raw[test], scale[test], horizon[test])
    raw_coverage = np.mean(actual[test] <= raw[test, 2])
    coverage = np.mean(actual[test] <= calibrated[:, 2])
    lower = np.mean(actual[test] < calibrated[:, 0])
    assert raw_coverage < 0.75
    assert 0.885 <= coverage <= 0.92
    assert 0.08 <= lower <= 0.115


def test_window_calibration_covers_window_totals_on_synthetic_data() -> None:
    rng = np.random.default_rng(5)
    origins, k_max, series = 60, 10, 80
    mean = rng.uniform(2.0, 30.0, series)

    def draw(n: int) -> np.ndarray:
        level = rng.lognormal(0.0, 0.25, (n, 1, series))  # shared shock => correlated days
        return rng.poisson(mean * level * np.ones((n, k_max, series))).astype(float)

    raw = np.zeros((origins, k_max, series, 3))
    raw[..., 0], raw[..., 1], raw[..., 2] = mean * 0.95, mean, mean * 1.05  # overconfident
    calibration = calibrate_windows(raw, draw(origins), range(1, 4), max_length=7)
    test = draw(3000)
    hits_cal, hits_raw = [], []
    for j in range(series):
        block = raw[0, :, j]
        m = block[1:8, 1].sum()
        spread = (block[1:8, 2] - block[1:8, 0]) / 2.5631031310892007
        sigma = max(math.sqrt(float((spread**2).sum())), calibration.min_sigma)
        q90 = m + calibration.scores_for(2, 7)[WINDOW_LEVELS.index(0.9)] * sigma
        totals = test[:, 1:8, j].sum(axis=1)
        hits_cal.append(np.mean(totals <= q90))
        hits_raw.append(np.mean(totals <= NormalApproxWindows(block).window(2, 7).quantile(0.9)))
    assert 0.87 <= float(np.mean(hits_cal)) <= 0.93
    assert float(np.mean(hits_raw)) < 0.8
    restored = WindowCalibration.from_json(json.loads(json.dumps(calibration.to_json())))
    np.testing.assert_allclose(restored.scores_for(2, 7), calibration.scores_for(2, 7), atol=1e-6)


def test_expected_costs_match_closed_form_for_a_uniform_total() -> None:
    levels = np.asarray(WINDOW_LEVELS)
    uniform = DemandDistribution(levels, levels * 10.0)  # D ~ Uniform(0, 10)
    assert uniform.quantile(0.5) == pytest.approx(5.0)
    assert uniform.expected_shortfall(5.0) == pytest.approx(1.25, abs=1e-3)
    assert uniform.expected_leftover(5.0) == pytest.approx(1.25, abs=1e-3)
    assert uniform.expected_shortfall(12.0) == 0.0


# ---------------------------------------------------------------------------
# Reorder policy (API_CONTRACT §2.2)
# ---------------------------------------------------------------------------
def test_shelf_life_cap_and_moq_rounding_never_break_the_cap() -> None:
    windows = NormalApproxWindows(_daily(8.0, 10.0, 12.0))
    decision = recommend_order(_item(), windows, horizon_days=7)
    assert decision.waste_cap_applied
    assert decision.cap == pytest.approx(20.0)  # p50 of the 2-day shelf-life window
    assert decision.need == pytest.approx(70 + 1.2815516 * (4 / 2.5631031) * math.sqrt(7), 1e-4)
    assert decision.order_qty == 18  # 20 rounds up to 24 > cap, so down to 3 x 6
    assert decision.rounded_down_for_cap
    position = decision.projected_stock + decision.order_qty
    assert decision.expected_stockout_cost_idr == round(
        decision.shelf_window.expected_shortfall(position) * 9000
    )  # H = 7 > S = 2: this order only serves the 2-day shelf-life window
    assert decision.expected_waste_cost_idr == round(
        decision.shelf_window.expected_leftover(position) * 9000
    )
    long_life = recommend_order(_item(shelf_life_days=5), windows, horizon_days=3)
    long_position = long_life.projected_stock + long_life.order_qty
    assert long_life.expected_stockout_cost_idr == round(
        long_life.demand_window.expected_shortfall(long_position) * 9000
    )


def test_non_perishables_round_up_to_moq_and_respect_stock_on_hand() -> None:
    windows = NormalApproxWindows(_daily(8.0, 10.0, 12.0))
    item = _item(is_perishable=False, shelf_life_days=365, lead_time_days=3, min_order_qty=12)
    decision = recommend_order(dataclasses.replace(item, on_hand_qty=25), windows, 7)
    assert decision.cap is None and not decision.waste_cap_applied
    assert decision.projected_stock == 0.0  # 25 on hand - 30 expected before delivery
    assert decision.order_qty == 84  # 75 units -> next multiple of 12
    assert decision.expected_waste_cost_idr == 0
    covered = recommend_order(dataclasses.replace(item, on_hand_qty=200), windows, 7)
    assert covered.order_qty == 0 and covered.raw_qty == 0
    orders = [
        recommend_order(dataclasses.replace(item, on_hand_qty=25), windows, 7, level).order_qty
        for level in SERVICE_LEVELS
    ]
    assert orders == sorted(orders)


def test_random_perishable_cases_never_exceed_the_cap() -> None:
    rng = np.random.default_rng(3)
    for _ in range(300):
        p50 = float(rng.uniform(0.5, 40))
        spread = float(rng.uniform(0, 0.8)) * p50
        windows = NormalApproxWindows(_daily(p50 - spread / 2, p50, p50 + spread))
        item = _item(
            shelf_life_days=int(rng.integers(2, 6)),
            min_order_qty=int(rng.integers(1, 13)),
            on_hand_qty=int(rng.integers(0, 60)),
            on_order_qty=int(rng.integers(0, 20)),
        )
        level = float(rng.choice(SERVICE_LEVELS))
        decision = recommend_order(item, windows, int(rng.integers(1, 15)), level)
        assert decision.order_qty % item.min_order_qty == 0
        assert decision.order_qty <= decision.cap + 1e-9
        assert decision.order_qty >= 0


# ---------------------------------------------------------------------------
# Explainability
# ---------------------------------------------------------------------------
def _context(**overrides) -> DemandContext:
    base = {
        "baseline_avg": 10.0,
        "prior_avg": 8.0,
        "stockout_days_28": 4,
        "weekday_index": dict.fromkeys(range(1, 8), 1.0),
        "payday_lift_pct": 10.0,
    }
    return DemandContext(**{**base, **overrides})


def _days(n: int, payday: int = 3) -> list[WindowDay]:
    return [
        WindowDay(
            day_of_week=(i % 7) + 1,
            is_payday=i < payday,
            is_holiday=False,
            season="none",
            holiday_name=None,
            p50=10.0,
        )
        for i in range(n)
    ]


def test_explainability_matches_the_contract_in_both_languages() -> None:
    windows = NormalApproxWindows(_daily(8.0, 10.0, 12.0))
    item = _item()
    decision = recommend_order(item, windows, 7)
    english = explain(item=item, decision=decision, context=_context(), window_days=_days(7))
    indonesian = explain(
        item=item, decision=decision, context=_context(), window_days=_days(7), language="id"
    )
    expected_keys = {
        "baseline_avg",
        "weekday_lift_pct",
        "holiday_or_payday_flag",
        "trend_direction",
        "waste_cap_applied",
        "top_reasons",
    }
    assert set(english) == expected_keys == set(indonesian)
    assert english["trend_direction"] == "up" and english["holiday_or_payday_flag"] == "payday"
    assert english["waste_cap_applied"] is True
    codes = [reason["code"] for reason in english["top_reasons"]]
    assert codes == ["WASTE_CAP", "MOQ_ROUNDING", "TREND_UP"]
    assert set(codes) <= set(REASON_CODES)
    assert english["top_reasons"][0]["message"] == (
        "Capped at 18 so stock sells before its 2-day shelf life ends."
    )
    assert indonesian["top_reasons"][0]["message"].startswith("Dibatasi 18")
    assert [r["params"] for r in english["top_reasons"]] == [
        r["params"] for r in indonesian["top_reasons"]
    ]
    assert set(MESSAGES["en"]) == set(MESSAGES["id"])


def test_explainability_reports_on_hand_cover_and_baseline() -> None:
    windows = NormalApproxWindows(_daily(8.0, 10.0, 12.0))
    item = _item(is_perishable=False, shelf_life_days=365, lead_time_days=3, on_hand_qty=500)
    decision = recommend_order(item, windows, 7)
    covered = explain(
        item=item,
        decision=decision,
        context=_context(prior_avg=10.0, stockout_days_28=0, payday_lift_pct=None),
        window_days=_days(7, payday=0),
    )
    assert covered["top_reasons"][0]["code"] == "ON_HAND_COVERS"
    quiet_item = dataclasses.replace(item, on_hand_qty=0, min_order_qty=1)
    quiet = explain(
        item=quiet_item,
        decision=recommend_order(quiet_item, windows, 7),
        context=_context(prior_avg=10.0, stockout_days_28=0, payday_lift_pct=None),
        window_days=_days(7, payday=0),
    )
    assert [r["code"] for r in quiet["top_reasons"]] == ["BASELINE"]
    assert quiet["trend_direction"] == "flat"


# ---------------------------------------------------------------------------
# Cost replay
# ---------------------------------------------------------------------------
def test_replay_series_matches_a_hand_computed_example() -> None:
    windows = NormalApproxWindows(_daily(5.0, 5.0, 5.0))
    item = _item(min_order_qty=1)
    units = forecasting.replay_series(
        item,
        windows,
        latent=np.array([5, 5, 1, 2]),
        initial_stock=4,
        pipeline={},
        review_days={1, 2, 3, 4},
        horizon_days=1,
        service_level=0.9,
    )
    # demand, sold, lost, waste, ordered (worked through day by day in the docstring order)
    assert units.tolist() == [13, 12, 1, 2, 15]


# ---------------------------------------------------------------------------
# LightGBM environment guard
# ---------------------------------------------------------------------------
def test_lightgbm_guard_fails_loudly_with_install_guidance(monkeypatch) -> None:
    real_import = builtins.__import__

    def broken_import(name, *args, **kwargs):
        if name == "lightgbm":
            raise OSError("Library not loaded: @rpath/libomp.dylib")
        return real_import(name, *args, **kwargs)

    monkeypatch.setattr(builtins, "__import__", broken_import)
    monkeypatch.delitem(__import__("sys").modules, "lightgbm", raising=False)
    with pytest.raises(LightGBMUnavailableError) as excinfo:
        require_lightgbm()
    message = str(excinfo.value)
    assert openmp_install_command() in message
    assert "never substitutes another model" in message
    assert "libgomp1" in openmp_install_command("Linux")
    assert openmp_install_command("Darwin") == "brew install libomp"


def test_cli_exits_with_guidance_when_lightgbm_is_missing(
    monkeypatch, capsys, seeded_db_path: Path, tmp_path: Path
) -> None:
    def unavailable():
        raise LightGBMUnavailableError("LightGBM could not be loaded. brew install libomp")

    monkeypatch.setattr(forecasting, "require_lightgbm", unavailable)
    code = forecasting.main(["--db", str(seeded_db_path), "--artifacts-dir", str(tmp_path)])
    assert code == 3
    assert "brew install libomp" in capsys.readouterr().err
    assert list(tmp_path.iterdir()) == []


# ---------------------------------------------------------------------------
# End to end on a subset (requires LightGBM)
# ---------------------------------------------------------------------------
@pytest.fixture(scope="module")
def small_run(seeded_db_path: Path, tmp_path_factory: pytest.TempPathFactory):
    require_lightgbm()  # raises with install guidance instead of skipping
    work = tmp_path_factory.mktemp("forecast")
    db_path = work / "parline.duckdb"
    shutil.copy(seeded_db_path, db_path)
    con = duckdb.connect(str(db_path), read_only=True)
    try:
        outputs = forecasting.run_forecasting(con, SMALL_CONFIG)
    finally:
        con.close()
    rows = forecasting.write_database(db_path, outputs)
    artifacts = work / "artifacts"
    forecasting.write_artifacts(artifacts, outputs)
    return outputs, db_path, artifacts, rows


@pytest.mark.slow
def test_end_to_end_metrics_artifact_follows_the_contract(small_run) -> None:
    outputs, _, artifacts, _ = small_run
    metrics = json.loads((artifacts / "metrics.json").read_text(encoding="utf-8"))
    assert metrics["is_simulated"] is True and "Not real business results" in metrics["disclaimer"]
    assert [m["model_name"] for m in metrics["models"]] == list(forecasting.MODEL_ORDER)
    for model in metrics["models"]:
        for key in (
            "mase",
            "wape_pct",
            "pinball_p90",
            "coverage_p90_pct",
            "interval_coverage_p10_p90_pct",
        ):
            assert isinstance(model[key], float) and model[key] >= 0
        assert set(model["business_cost_idr"]) == {"stockout", "waste", "total"}
    assert set(metrics["variants"]) == {"h14", "h30"}
    assert len(metrics["backtest_design"]["origins"]) == 3
    production = metrics["production"]
    assert production["run_id"] == "production-20261201"
    assert production["calibration_window"] == {"start": "2026-10-20", "end": "2026-11-30"}
    for name in metrics["artifacts"]:
        assert (artifacts / name).exists()
    assert outputs.metrics == metrics


@pytest.mark.slow
def test_end_to_end_quantiles_are_ordered_and_coverage_is_calibrated(small_run) -> None:
    outputs, _, _, _ = small_run
    for model, by_origin in outputs.forecasts.items():
        for quantiles in by_origin.values():
            assert (quantiles >= 0).all(), model
            assert (np.diff(quantiles, axis=-1) >= -1e-9).all(), model
    summary = {row["model_name"]: row for row in outputs.metrics["variants"]["h14"]["models"]}
    conformal = summary["lgbm_conformal"]["coverage_p90_pct"]
    assert 80.0 <= conformal <= 98.0
    assert summary["lgbm_conformal"]["n_excluded_stockout"] > 0


@pytest.mark.slow
def test_end_to_end_database_rows_agree_with_sql_metrics(small_run) -> None:
    outputs, db_path, _, rows = small_run
    con = duckdb.connect(str(db_path), read_only=True)
    try:
        assert con.execute("SELECT COUNT(*) FROM forecasts").fetchone()[0] == rows
        orphans = con.execute(
            "SELECT COUNT(*) FROM forecasts f ANTI JOIN forecast_runs r ON r.run_id = f.run_id"
        ).fetchone()[0]
        assert orphans == 0
        runs = dict(con.execute("SELECT run_id, run_kind FROM forecast_runs").fetchall())
        assert sorted(runs.values()) == ["backtest"] * 3 + ["production"]
        bad = con.execute(
            "SELECT COUNT(*) FROM forecasts WHERE target_date <= origin_date OR p10 > p50 "
            "OR p50 > p90 OR p10 < 0"
        ).fetchone()[0]
        assert bad == 0
        production_models = con.execute(
            "SELECT DISTINCT model_name FROM forecasts WHERE run_id = 'production-20261201' "
            "ORDER BY 1"
        ).fetchall()
        assert production_models == [("lgbm_conformal",), ("lgbm_quantile_raw",)]
        stored = con.execute(
            "SELECT params_json FROM forecast_runs WHERE run_id = 'production-20261201'"
        ).fetchone()[0]
        calibration = WindowCalibration.from_json(json.loads(stored)["window_calibration"])
        np.testing.assert_allclose(
            calibration.scores_for(2, 7), outputs.production.windows.scores_for(2, 7), atol=1e-5
        )
        latest = outputs.origins[-1]
        run_id = f"backtest-{outputs.panel.date_at(latest):%Y%m%d}"
        sql = run_query(con, "forecast_accuracy", {"run_id": run_id})
        latent = forecasting.load_latent_demand(con, outputs.panel)
    finally:
        con.close()
    frame = forecasting.score_frame(outputs.panel, latent, outputs.forecasts, [latest], 14)
    for model in forecasting.MODEL_ORDER:
        python = forecasting.accuracy(frame[frame["model_name"] == model])
        overall = sql[(sql["model_name"] == model) & (sql["dimension"] == "overall")].iloc[0]
        assert overall["n_obs"] == python["n_evaluated"]
        assert overall["wape_pct"] == pytest.approx(python["wape_pct"], abs=2e-3)
        assert overall["coverage_p90_pct"] == pytest.approx(python["coverage_p90_pct"], abs=2e-3)
        assert overall["pinball_p90"] == pytest.approx(python["pinball_p90"], abs=2e-3)


@pytest.mark.slow
def test_end_to_end_cost_replay_and_explainability(small_run) -> None:
    outputs, _, artifacts, _ = small_run
    costs = outputs.costs
    policies = set(costs["policy"])
    assert (
        set(forecasting.MODEL_ORDER)
        | {
            forecasting.ABLATION_POLICY,
            "as_simulated_store_heuristic",
        }
        == policies
    )
    assert (costs[["stockout_cost_idr", "waste_cost_idr"]] >= 0).all().all()
    assert (costs["sold_units"] + costs["lost_units"] == costs["demand_units"]).all()
    non_perishable = costs[costs["segment"] == "non_perishable"]
    assert (non_perishable["waste_cost_idr"] == 0).all()
    levels = costs[(costs["policy"] == "lgbm_conformal") & (costs["segment"] == "all")]
    assert sorted(levels["service_level"]) == list(SERVICE_LEVELS)

    payload = json.loads((artifacts / "explainability.json").read_text(encoding="utf-8"))
    assert payload["is_simulated"] is True
    assert len(payload["items"]) == len(SUBSET)
    series = outputs.panel.series.set_index(["branch_id", "sku_id"])
    for item in payload["items"]:
        moq = int(series.loc[(item["branch_id"], item["sku_id"]), "min_order_qty"])
        assert item["recommended_order_qty"] % moq == 0
        for block in (item["explainability"], item["explainability_id"]):
            assert 1 <= len(block["top_reasons"]) <= 3
            assert {r["code"] for r in block["top_reasons"]} <= set(REASON_CODES)
        assert item["demand"]["p10"] <= item["demand"]["p50"] <= item["demand"]["p90"]


@pytest.mark.slow
def test_end_to_end_lightgbm_fit_is_deterministic(small_run) -> None:
    outputs, _, _, _ = small_run
    origin = outputs.origins[-1]
    again = forecasting.fit_cutoff(
        outputs.panel, compute_history(outputs.panel), origin, SMALL_CONFIG
    )
    np.testing.assert_array_equal(again.raw, outputs.cutoffs[origin].raw)
    np.testing.assert_array_equal(again.conformal, outputs.cutoffs[origin].conformal)


@pytest.mark.slow
def test_rewriting_forecasts_is_atomic_and_idempotent(small_run) -> None:
    outputs, db_path, _, rows = small_run
    assert forecasting.write_database(db_path, outputs) == rows  # replaces, never duplicates
    con = duckdb.connect(str(db_path), read_only=True)
    try:
        assert con.execute("SELECT COUNT(*) FROM forecasts").fetchone()[0] == rows
        assert con.execute("SELECT COUNT(*) FROM forecast_runs").fetchone()[0] == 4
    finally:
        con.close()


@pytest.mark.slow
def test_forecast_runs_referenced_by_purchase_orders_are_never_replaced(small_run) -> None:
    outputs, db_path, artifacts, rows = small_run
    assert forecasting.is_current(db_path, artifacts, SMALL_CONFIG)
    assert not forecasting.is_current(
        db_path, artifacts, dataclasses.replace(SMALL_CONFIG, calibration_days=35)
    )
    con = duckdb.connect(str(db_path))
    try:
        manager = con.execute("SELECT user_id FROM users WHERE role = 'area_manager'").fetchone()[0]
        con.execute(
            "INSERT INTO purchase_orders (branch_id, horizon_days, service_level, "
            "forecast_run_id, created_by) VALUES ('BR01', 7, 0.9, 'production-20261201', ?)",
            [manager],
        )
    finally:
        con.close()
    with pytest.raises(forecasting.ForecastRunInUseError, match="rebuild the demo database"):
        forecasting.write_database(db_path, outputs)
    con = duckdb.connect(str(db_path), read_only=True)
    try:
        assert con.execute("SELECT COUNT(*) FROM forecasts").fetchone()[0] == rows
    finally:
        con.close()
