"""POST /api/v1/stock-counts/batch: idempotent offline outbox upload (API_CONTRACT §3.5)."""

from __future__ import annotations

from typing import Any

from fastapi import APIRouter

from app.auth import CurrentUserDep
from app.deps import DbDep, RequestIdDep, error_responses
from app.schemas import StockCountBatch, StockCountBatchResponse
from app.services.stock_service import apply_batch

router = APIRouter(prefix="/api/v1/stock-counts", tags=["stock-counts"])


@router.post(
    "/batch",
    response_model=StockCountBatchResponse,
    summary="Apply a batch of offline stock counts (per-event accepted / duplicate / conflict)",
    responses=error_responses(401, 403, 422, 503),
)
def upload_batch(
    batch: StockCountBatch, user: CurrentUserDep, db: DbDep, request_id: RequestIdDep
) -> dict[str, Any]:
    return apply_batch(db, user, batch, request_id)
