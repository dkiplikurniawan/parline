"""GET /api/v1/forecasts/recommendations (API_CONTRACT §3.6)."""

from __future__ import annotations

from typing import Annotated, Any

from fastapi import APIRouter, Query

from app.auth import CurrentUserDep, ensure_branch_access
from app.deps import ArtifactsDep, DbDep, LanguageDep, StoreDep, error_responses
from app.schemas import InventoryStatus, RecommendationsResponse, ServiceLevel
from app.services.forecast_service import recommendations

router = APIRouter(prefix="/api/v1/forecasts", tags=["forecasts"])


@router.get(
    "/recommendations",
    response_model=RecommendationsResponse,
    summary="Calibrated demand quantiles, order quantities and explanations for a branch",
    responses=error_responses(401, 403, 404, 422, 503),
)
def get_recommendations(
    user: CurrentUserDep,
    db: DbDep,
    store: StoreDep,
    artifacts: ArtifactsDep,
    language: LanguageDep,
    branch_id: Annotated[str, Query(min_length=1, max_length=16)],
    horizon_days: Annotated[int, Query(ge=1, le=14)] = 7,
    service_level: ServiceLevel = 0.9,
    sku_id: Annotated[str | None, Query(max_length=16)] = None,
    status: Annotated[list[InventoryStatus] | None, Query()] = None,
    include_daily: bool = False,
    include_history: bool = False,
) -> dict[str, Any]:
    ensure_branch_access(db, user, branch_id)
    with db.read() as con:
        return recommendations(
            con,
            store,
            artifacts,
            branch_id=branch_id,
            horizon_days=horizon_days,
            service_level=service_level,
            sku_ids={sku_id} if sku_id is not None else None,
            statuses=set(status) if status else None,
            include_daily=include_daily,
            include_history=include_history,
            language=language,
        )
