"""KPI endpoint (API_CONTRACT §3.11): live SQL over the simulated history + metrics.json."""

from __future__ import annotations

from datetime import timedelta
from typing import Any

import duckdb
import pandas as pd

from app.artifacts import ArtifactStore
from data.sql_runner import run_query

GENERATOR = "backend/data/data_pipeline.py"
ACCURACY_FIELDS = (
    "model_name",
    "mase",
    "wape_pct",
    "pinball_p90",
    "coverage_p90_pct",
    "interval_coverage_p10_p90_pct",
    "business_cost_idr",
)


def model_accuracy(artifacts: ArtifactStore) -> dict[str, Any] | None:
    metrics = artifacts.metrics()
    if metrics is None or "models" not in metrics:
        return None
    return {
        "source": "backend/artifacts/metrics.json",
        "generated_at": metrics.get("generated_at", ""),
        "is_simulated": bool(metrics.get("is_simulated", True)),
        "models": [{key: model[key] for key in ACCURACY_FIELDS} for model in metrics["models"]],
    }


def kpis(
    con: duckdb.DuckDBPyConnection,
    artifacts: ArtifactStore,
    *,
    branch_id: str | None,
    visible: list[str],
    window_days: int,
) -> dict[str, Any]:
    provenance = con.execute(
        """
        SELECT is_simulated, dataset_id, random_seed, history_start_date, history_end_date,
               business_as_of_date, disclaimer
        FROM data_provenance
        """
    ).fetchone()
    end = provenance[4]
    start = end - timedelta(days=window_days - 1)
    params = {"start_date": start, "end_date": end, "branch_id": branch_id}
    frame = run_query(con, "operations_kpis", params)
    rows = {row["branch_id"]: row for row in frame.to_dict(orient="records")}
    if branch_id is None and not set(rows) - {"ALL"} <= set(visible):
        # The ROLLUP total spans every branch. The simulated chain has a single area, so a
        # manager sees all of it; a second area would need a per-area total, not this one.
        raise RuntimeError("operations_kpis total covers branches outside the caller's area")
    total = rows[branch_id] if branch_id is not None else rows["ALL"]
    by_branch = [
        {
            "branch_id": b,
            "stockout_rate_pct": float(rows[b]["stockout_rate_pct"]),
            "estimated_lost_sales_idr": int(rows[b]["est_lost_sales_idr"]),
            "waste_cost_idr": int(rows[b]["waste_cost_idr"]),
        }
        for b in sorted(rows)
        if b != "ALL" and b in visible
    ]
    accuracy = model_accuracy(artifacts)
    waste_rate = total["waste_rate_pct"]
    return {
        "provenance": {
            "is_simulated": bool(provenance[0]),
            "dataset_id": provenance[1],
            "generator": GENERATOR,
            "random_seed": int(provenance[2]),
            "history_start_date": provenance[3],
            "history_end_date": end,
            "business_as_of_date": provenance[5],
            "disclaimer": provenance[6],
        },
        "window": {
            "start_date": start,
            "end_date": end,
            "days": window_days,
            "branch_id": branch_id,
        },
        "operations": {
            "revenue_idr": int(total["revenue_idr"]),
            "stockout_rate_pct": float(total["stockout_rate_pct"]),
            "estimated_lost_sales_idr": int(total["est_lost_sales_idr"]),
            "waste_cost_idr": int(total["waste_cost_idr"]),
            "waste_rate_pct": None if pd.isna(waste_rate) else float(waste_rate),
        },
        "by_branch": by_branch,
        "model_accuracy": accuracy,
        "model_accuracy_status": "ok" if accuracy is not None else "unavailable",
    }
