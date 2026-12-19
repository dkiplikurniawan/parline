"""Shared fixtures: one simulated database per test session (built in a temp dir), plus a
copy of it with a small production forecast run for the API and dashboard tests."""

from __future__ import annotations

import shutil
from collections.abc import Iterator
from pathlib import Path

import duckdb
import pytest

from data import forecasting
from data.data_pipeline import build_database
from data.forecast_models import LgbmSettings, require_lightgbm

TEST_DEMO_PASSWORD = "test-demo-password"
# Every series (the API needs forecasts for all 250), with reduced settings for speed.
API_FORECAST_CONFIG = forecasting.ForecastConfig(
    n_origins=1,
    train_stride=15,
    lgbm=LgbmSettings(rounds=30, min_data_in_leaf=100, threads=4),
    workers=4,
)


@pytest.fixture(scope="session")
def seeded_db_path(tmp_path_factory: pytest.TempPathFactory) -> Path:
    path = tmp_path_factory.mktemp("seeded") / "parline.duckdb"
    build_database(path, demo_password=TEST_DEMO_PASSWORD)
    return path


@pytest.fixture(scope="session")
def db(seeded_db_path: Path) -> Iterator[duckdb.DuckDBPyConnection]:
    con = duckdb.connect(str(seeded_db_path), read_only=True)
    yield con
    con.close()


@pytest.fixture(scope="session")
def api_paths(seeded_db_path: Path, tmp_path_factory: pytest.TempPathFactory) -> tuple[Path, Path]:
    require_lightgbm()  # raises with install guidance instead of skipping
    work = tmp_path_factory.mktemp("api")
    db_path = work / "parline.duckdb"
    shutil.copy(seeded_db_path, db_path)
    con = duckdb.connect(str(db_path), read_only=True)
    try:
        outputs = forecasting.run_forecasting(con, API_FORECAST_CONFIG)
    finally:
        con.close()
    forecasting.write_database(db_path, outputs)
    artifacts = work / "artifacts"
    forecasting.write_artifacts(artifacts, outputs)
    return db_path, artifacts
