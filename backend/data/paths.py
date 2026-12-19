"""Filesystem locations shared by the pipeline, the SQL runner, forecasting and the API."""

from __future__ import annotations

import os
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parents[1]
DATA_DIR = BACKEND_DIR / "data"
SCHEMA_PATH = DATA_DIR / "schema.sql"
SQL_QUERIES_PATH = DATA_DIR / "sql_queries.sql"
ARTIFACTS_DIR = BACKEND_DIR / "artifacts"

DB_PATH_ENV_VAR = "PARLINE_DB_PATH"
ARTIFACTS_DIR_ENV_VAR = "PARLINE_ARTIFACTS_DIR"
DEFAULT_DB_PATH = BACKEND_DIR / "parline.duckdb"
ENV_FILE = BACKEND_DIR / ".env"


def load_local_env() -> bool:
    """Export ``backend/.env`` into ``os.environ`` for the command-line entry points.

    Variables already set in the environment win, so Docker / CI settings are never
    overridden. Returns True when the file existed and was loaded.
    """
    if not ENV_FILE.exists():
        return False
    from dotenv import load_dotenv

    return load_dotenv(ENV_FILE, override=False)


def default_db_path() -> Path:
    """Return the database path from ``PARLINE_DB_PATH`` or the backend default."""
    configured = os.environ.get(DB_PATH_ENV_VAR, "").strip()
    return Path(configured).expanduser().resolve() if configured else DEFAULT_DB_PATH


def default_artifacts_dir() -> Path:
    """Return the artifacts directory from ``PARLINE_ARTIFACTS_DIR`` or the default."""
    configured = os.environ.get(ARTIFACTS_DIR_ENV_VAR, "").strip()
    return Path(configured).expanduser().resolve() if configured else ARTIFACTS_DIR
