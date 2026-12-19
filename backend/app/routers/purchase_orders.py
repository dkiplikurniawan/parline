"""Purchase-order drafts, review and decisions (API_CONTRACT §3.7-3.10)."""

from __future__ import annotations

from typing import Annotated, Any, Literal

from fastapi import APIRouter, Path, Query, status

from app.auth import CurrentUserDep, ManagerDep
from app.deps import ArtifactsDep, DbDep, LanguageDep, RequestIdDep, StoreDep, error_responses
from app.schemas import (
    DecisionRequest,
    PurchaseOrderCreate,
    PurchaseOrderDetail,
    PurchaseOrderPage,
)
from app.services import po_service

router = APIRouter(prefix="/api/v1/purchase-orders", tags=["purchase-orders"])
PoId = Annotated[int, Path(ge=1)]


@router.post(
    "",
    response_model=PurchaseOrderDetail,
    status_code=status.HTTP_201_CREATED,
    summary="Create a draft PO from the current recommendations (area manager)",
    responses=error_responses(401, 403, 404, 409, 422, 503),
)
def create_purchase_order(
    body: PurchaseOrderCreate,
    user: ManagerDep,
    db: DbDep,
    store: StoreDep,
    artifacts: ArtifactsDep,
    request_id: RequestIdDep,
    language: LanguageDep,
) -> dict[str, Any]:
    return po_service.create_draft(db, store, artifacts, user, body, request_id, language)


@router.get(
    "",
    response_model=PurchaseOrderPage,
    summary="List purchase orders (staff see their own branch, read-only)",
    responses=error_responses(401, 403, 404, 422),
)
def list_purchase_orders(
    user: CurrentUserDep,
    db: DbDep,
    branch_id: Annotated[str | None, Query(max_length=16)] = None,
    status: Literal["draft", "approved", "rejected"] | None = None,
    page: Annotated[int, Query(ge=1)] = 1,
    page_size: Annotated[int, Query(ge=1, le=100)] = 25,
) -> dict[str, Any]:
    with db.read() as con:
        return po_service.list_pos(
            con, db, user, branch_id=branch_id, status=status, page=page, page_size=page_size
        )


@router.get(
    "/{po_id}",
    response_model=PurchaseOrderDetail,
    summary="One purchase order with its items and explainability snapshot",
    responses=error_responses(401, 403, 404, 422),
)
def get_purchase_order(
    po_id: PoId, user: CurrentUserDep, db: DbDep, language: LanguageDep
) -> dict[str, Any]:
    with db.read() as con:
        return po_service.po_detail(con, user, po_id, language, db)


@router.post(
    "/{po_id}/decision",
    response_model=PurchaseOrderDetail,
    summary="Approve, modify (with reason) or reject a draft PO (area manager)",
    responses=error_responses(401, 403, 404, 409, 422),
)
def decide_purchase_order(
    po_id: PoId,
    body: DecisionRequest,
    user: ManagerDep,
    db: DbDep,
    request_id: RequestIdDep,
    language: LanguageDep,
) -> dict[str, Any]:
    return po_service.decide(db, user, po_id, body, request_id, language)
