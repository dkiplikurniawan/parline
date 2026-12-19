"""Load and run the named analytical queries in ``sql_queries.sql``.

Usage (from ``backend/``)::

    python -m data.sql_runner --list
    python -m data.sql_runner abc_xyz_segmentation --window-days 364
    python -m data.sql_runner branch_stockout_lost_sales --branch BR03 --csv out.csv

Python callers use :func:`run_query`, which binds only the parameters a query references
(DuckDB rejects unused named parameters) and fills defaults from ``data_provenance``.
"""

from __future__ import annotations

import argparse
import re
import sys
from datetime import date, timedelta
from functools import lru_cache
from pathlib import Path
from typing import Any

import duckdb
import pandas as pd

from data.paths import SQL_QUERIES_PATH, default_db_path, load_local_env

_NAME_MARKER = re.compile(r"^--\s*name:\s*([a-z0-9_]+)\s*$", re.MULTILINE)
_PARAMETER = re.compile(r"\$([a-z_][a-z0-9_]*)")

DEFAULT_WINDOW_DAYS = 28
# Queries whose analysis needs a longer default window than the 28-day operational view.
QUERY_WINDOW_DAYS: dict[str, int] = {
    "abc_xyz_segmentation": 364,
    "waste_cost_monthly_running": 365,
    "lost_sales_estimate_validation": 365,
}


def parse_queries(text: str) -> dict[str, str]:
    """Split SQL text into ``{name: sql}`` using ``-- name:`` markers."""
    markers = list(_NAME_MARKER.finditer(text))
    if not markers:
        raise ValueError("no '-- name:' markers found in SQL file")
    queries: dict[str, str] = {}
    for index, marker in enumerate(markers):
        end = markers[index + 1].start() if index + 1 < len(markers) else len(text)
        name, body = marker.group(1), text[marker.end() : end].strip()
        if name in queries:
            raise ValueError(f"duplicate query name: {name}")
        if not body:
            raise ValueError(f"query {name} has no SQL body")
        queries[name] = body
    return queries


@lru_cache(maxsize=4)
def load_queries(path: Path = SQL_QUERIES_PATH) -> dict[str, str]:
    return parse_queries(Path(path).read_text(encoding="utf-8"))


def referenced_parameters(sql: str) -> set[str]:
    return set(_PARAMETER.findall(sql))


def default_parameters(
    con: duckdb.DuckDBPyConnection, query_name: str, window_days: int | None = None
) -> dict[str, Any]:
    """Window ending on the last simulated day, sized for the query."""
    row = con.execute("SELECT history_end_date FROM data_provenance").fetchone()
    if row is None:
        raise RuntimeError("data_provenance is empty; run data_pipeline.py first")
    end: date = row[0]
    days = window_days or QUERY_WINDOW_DAYS.get(query_name, DEFAULT_WINDOW_DAYS)
    return {
        "start_date": end - timedelta(days=days - 1),
        "end_date": end,
        "branch_id": None,
        "run_id": None,
    }


def run_query(
    con: duckdb.DuckDBPyConnection,
    name: str,
    params: dict[str, Any] | None = None,
    *,
    window_days: int | None = None,
    queries: dict[str, str] | None = None,
) -> pd.DataFrame:
    """Run a named query and return a DataFrame."""
    catalog = queries if queries is not None else load_queries()
    if name not in catalog:
        raise KeyError(f"unknown query {name!r}; available: {', '.join(sorted(catalog))}")
    sql = catalog[name]
    needed = referenced_parameters(sql)
    merged = dict(params or {})
    if needed - merged.keys():  # only consult data_provenance when something is missing
        merged = {**default_parameters(con, name, window_days), **merged}
    missing = needed - merged.keys()
    if missing:
        raise ValueError(f"query {name!r} is missing parameters: {sorted(missing)}")
    return con.execute(sql, {key: merged[key] for key in needed}).df()


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Run ParLine analytical SQL queries.")
    parser.add_argument("query", nargs="?", help="query name (see --list)")
    parser.add_argument("--list", action="store_true", help="list available queries")
    parser.add_argument("--db", type=Path, default=None, help="DuckDB file")
    parser.add_argument("--branch", default=None, help="branch_id filter, e.g. BR01")
    parser.add_argument("--start", type=date.fromisoformat, default=None, help="YYYY-MM-DD")
    parser.add_argument("--end", type=date.fromisoformat, default=None, help="YYYY-MM-DD")
    parser.add_argument(
        "--window-days",
        type=int,
        default=None,
        help="window length ending on the last simulated day",
    )
    parser.add_argument("--run-id", default=None, help="forecast run for forecast_accuracy")
    parser.add_argument("--csv", type=Path, default=None, help="write the result to CSV")
    load_local_env()
    args = parser.parse_args(argv)

    if args.list:
        for name in sorted(load_queries()):
            print(name)
        return 0
    if not args.query:
        parser.error("a query name is required (or use --list)")

    params: dict[str, Any] = {"branch_id": args.branch, "run_id": args.run_id}
    if args.start:
        params["start_date"] = args.start
    if args.end:
        params["end_date"] = args.end
    db_path = args.db or default_db_path()
    if not db_path.exists():
        print(f"database not found: {db_path} (run: python -m data.data_pipeline)", file=sys.stderr)
        return 2
    with duckdb.connect(str(db_path), read_only=True) as con:
        frame = run_query(con, args.query, params, window_days=args.window_days)
    if args.csv:
        frame.to_csv(args.csv, index=False)
        print(f"wrote {len(frame)} rows to {args.csv}")
    else:
        with pd.option_context("display.max_columns", None, "display.width", 200):
            print(frame.to_string(index=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
