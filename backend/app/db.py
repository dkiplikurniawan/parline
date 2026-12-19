"""DuckDB access with short-lived connections.

DuckDB allows one read-write process per database file. The API, the Streamlit dashboard
and the batch jobs are separate processes, so none of them keeps the file open: each
request opens a connection, does its work and closes it. If another process holds the
lock for a moment, opening is retried until ``lock_timeout`` and then reported as 503.

Writes inside the API are serialised by a process-wide lock and run in one transaction,
so the version check and the update of a stock count can never interleave.
"""

from __future__ import annotations

import threading
import time
from collections.abc import Iterator
from contextlib import contextmanager
from pathlib import Path

import duckdb


class DatabaseUnavailableError(RuntimeError):
    """The database file is missing or stayed locked by another process."""


def _is_lock_error(exc: duckdb.Error) -> bool:
    text = str(exc).lower()
    return "lock" in text or "conflicting lock" in text


class Database:
    def __init__(self, path: Path, lock_timeout: float = 5.0) -> None:
        self.path = Path(path)
        self.lock_timeout = lock_timeout
        self._write_lock = threading.Lock()

    def _open(self) -> duckdb.DuckDBPyConnection:
        if not self.path.exists():
            raise DatabaseUnavailableError(
                f"database file {self.path} not found; run python -m data.data_pipeline"
            )
        deadline = time.monotonic() + self.lock_timeout
        delay = 0.05
        while True:
            try:
                return duckdb.connect(str(self.path))
            except duckdb.IOException as exc:
                if not _is_lock_error(exc) or time.monotonic() >= deadline:
                    raise DatabaseUnavailableError(f"database is unavailable: {exc}") from exc
                time.sleep(delay)
                delay = min(delay * 2, 0.4)

    @contextmanager
    def read(self) -> Iterator[duckdb.DuckDBPyConnection]:
        con = self._open()
        try:
            yield con
        finally:
            con.close()

    @contextmanager
    def write(self) -> Iterator[duckdb.DuckDBPyConnection]:
        """One serialised transaction: committed on success, rolled back on any error."""
        with self._write_lock:
            con = self._open()
            try:
                con.execute("BEGIN TRANSACTION")
                try:
                    yield con
                except BaseException:
                    con.execute("ROLLBACK")
                    raise
                con.execute("COMMIT")
            finally:
                con.close()
