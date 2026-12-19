"""Branch exception overview and branch inventory (API_CONTRACT §3.3, §3.4)."""

from __future__ import annotations

from typing import Annotated, Any, Literal

from fastapi import APIRouter, Query

from app.auth import CurrentUserDep, ensure_branch_access, visible_branches
from app.deps import DbDep, StoreDep, error_responses
from app.schemas import BranchListResponse, Category, InventoryPage, InventoryStatus
from app.services.stock_service import branch_overview, inventory_page

router = APIRouter(prefix="/api/v1/branches", tags=["branches"])


@router.get(
    "",
    response_model=BranchListResponse,
    summary="Branches the caller can see, most urgent first",
    responses=error_responses(401, 503),
)
def list_branches(user: CurrentUserDep, db: DbDep, store: StoreDep) -> dict[str, Any]:
    branch_ids = visible_branches(db, user)
    with db.read() as con:
        return branch_overview(con, store, branch_ids)


@router.get(
    "/{branch_id}/inventory",
    response_model=InventoryPage,
    summary="Inventory of one branch with server-computed status",
    responses=error_responses(401, 403, 404, 422, 503),
)
def branch_inventory(
    branch_id: str,
    user: CurrentUserDep,
    db: DbDep,
    store: StoreDep,
    q: Annotated[str | None, Query(max_length=100)] = None,
    barcode: Annotated[str | None, Query(pattern=r"^\d{13}$")] = None,
    status: Annotated[list[InventoryStatus] | None, Query()] = None,
    category: Category | None = None,
    perishable: bool | None = None,
    sort: Literal["urgency", "name", "days_of_cover"] = "urgency",
    page: Annotated[int, Query(ge=1)] = 1,
    page_size: Annotated[int, Query(ge=1, le=100)] = 25,
) -> dict[str, Any]:
    ensure_branch_access(db, user, branch_id)
    with db.read() as con:
        return inventory_page(
            con,
            store,
            branch_id=branch_id,
            q=q,
            barcode=barcode,
            statuses=set(status) if status else None,
            category=category,
            perishable=perishable,
            sort=sort,
            page=page,
            page_size=page_size,
        )
