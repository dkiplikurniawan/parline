"""GET /api/v1/analytics/kpis (API_CONTRACT §3.11)."""

from __future__ import annotations

from typing import Annotated, Any

from fastapi import APIRouter, Query

from app.auth import CurrentUserDep, ensure_branch_access, visible_branches
from app.deps import ArtifactsDep, DbDep, error_responses
from app.schemas import KpiResponse
from app.services.analytics_service import kpis

router = APIRouter(prefix="/api/v1/analytics", tags=["analytics"])


@router.get(
    "/kpis",
    response_model=KpiResponse,
    summary="Operational KPIs (live SQL) and backtest accuracy (metrics.json); simulated data",
    responses=error_responses(401, 403, 404, 422),
)
def get_kpis(
    user: CurrentUserDep,
    db: DbDep,
    artifacts: ArtifactsDep,
    branch_id: Annotated[str | None, Query(max_length=16)] = None,
    window_days: Annotated[int, Query(ge=7, le=90)] = 28,
) -> dict[str, Any]:
    if branch_id is not None:
        ensure_branch_access(db, user, branch_id)
    elif not user.is_manager:
        branch_id = user.branch_id  # staff are always scoped to their own branch
    visible = visible_branches(db, user)
    with db.read() as con:
        return kpis(con, artifacts, branch_id=branch_id, visible=visible, window_days=window_days)
