"""Purchase-order lifecycle: draft from recommendations, review, decide (API_CONTRACT §3.7-3.10).

Every create and decision writes an ``audit_logs`` row in the same transaction. Modify and
reject always carry a 3-500 character reason. Approved quantities are added to
``inventory_snapshots.on_order_qty`` (the counted-stock ``version`` is not touched).
"""

from __future__ import annotations

import json
from typing import Any

import duckdb

from app.artifacts import ArtifactStore
from app.auth import CurrentUser, ensure_branch_access, visible_branches
from app.db import Database
from app.errors import ApiError
from app.i18n import message
from app.schemas import DecisionRequest, PurchaseOrderCreate
from app.services.forecast_service import ForecastStore, recommendations
from app.services.stock_service import utc, utc_now_naive

REASON_MIN, REASON_MAX = 3, 500

_SUMMARY_SQL = """
    SELECT p.po_id, p.branch_id, p.status, p.decision, p.horizon_days, p.service_level,
           p.forecast_run_id, p.created_at, creator.username, p.decided_at, decider.username,
           p.decision_reason,
           COUNT(i.po_item_id) AS item_count,
           COALESCE(SUM(i.recommended_qty * i.unit_cost), 0) AS recommended_value,
           SUM(i.approved_qty * i.unit_cost) AS approved_value
    FROM purchase_orders AS p
    JOIN users AS creator ON creator.user_id = p.created_by
    LEFT JOIN users AS decider ON decider.user_id = p.decided_by
    LEFT JOIN po_items AS i ON i.po_id = p.po_id
"""
_SUMMARY_GROUP = """
    GROUP BY p.po_id, p.branch_id, p.status, p.decision, p.horizon_days, p.service_level,
             p.forecast_run_id, p.created_at, creator.username, p.decided_at, decider.username,
             p.decision_reason
"""


def _summary(row: tuple) -> dict[str, Any]:
    status = row[2]
    approved_value = None
    if status == "approved":
        approved_value = int(row[14] or 0)
    elif status == "rejected":
        approved_value = 0
    return {
        "po_id": int(row[0]),
        "branch_id": row[1],
        "status": status,
        "decision": row[3],
        "horizon_days": int(row[4]),
        "service_level": float(row[5]),
        "forecast_run_id": row[6],
        "created_at": utc(row[7]),
        "created_by": row[8],
        "decided_at": utc(row[9]),
        "decided_by": row[10],
        "item_count": int(row[12]),
        "total_recommended_value_idr": int(row[13]),
        "total_approved_value_idr": approved_value,
        "_decision_reason": row[11],
    }


def _check_reason(value: str | None, field: str) -> str:
    reason = (value or "").strip()
    if len(reason) < REASON_MIN:
        raise ApiError(
            422,
            "OVERRIDE_REASON_REQUIRED",
            [{"field": field, "issue": f"must be {REASON_MIN}-{REASON_MAX} characters"}],
        )
    if len(reason) > REASON_MAX:
        raise ApiError(
            422, "VALIDATION_ERROR", [{"field": field, "issue": f"at most {REASON_MAX} characters"}]
        )
    return reason


def _audit(
    con: duckdb.DuckDBPyConnection,
    user: CurrentUser,
    action: str,
    po_id: int,
    reason: str | None,
    before: Any,
    after: Any,
    request_id: str,
) -> None:
    con.execute(
        """
        INSERT INTO audit_logs (actor_user_id, actor_role, action, entity_type, entity_id,
                                reason, before_json, after_json, request_id)
        VALUES (?, ?, ?, 'purchase_order', ?, ?, ?, ?, ?)
        """,
        [
            user.user_id,
            user.role,
            action,
            str(po_id),
            reason,
            json.dumps(before) if before is not None else None,
            json.dumps(after),
            request_id,
        ],
    )


# ---------------------------------------------------------------------------
# Read
# ---------------------------------------------------------------------------
def po_detail(
    con: duckdb.DuckDBPyConnection, user: CurrentUser, po_id: int, language: str, db: Database
) -> dict[str, Any]:
    row = con.execute(_SUMMARY_SQL + " WHERE p.po_id = ? " + _SUMMARY_GROUP, [po_id]).fetchone()
    if row is None:
        raise ApiError(404, "NOT_FOUND", [{"field": "po_id", "issue": "unknown purchase order"}])
    summary = _summary(row)
    if summary["branch_id"] not in visible_branches(db, user):
        raise ApiError(403, "BRANCH_ACCESS_DENIED")
    items = con.execute(
        """
        SELECT i.po_item_id, i.sku_id, s.name, s.is_perishable, i.recommended_qty,
               i.approved_qty, i.override_reason, i.unit_cost, i.p10_demand, i.p50_demand,
               i.p90_demand, i.on_hand_at_draft, i.waste_cap_applied, i.explainability_json
        FROM po_items AS i JOIN skus AS s ON s.sku_id = i.sku_id
        WHERE i.po_id = ?
        ORDER BY i.sku_id
        """,
        [po_id],
    ).fetchall()
    reason = summary.pop("_decision_reason")
    detail = {
        **summary,
        "decision_reason": reason if summary["status"] != "draft" else None,
        "items": [
            {
                "po_item_id": int(item[0]),
                "sku_id": item[1],
                "name": item[2],
                "is_perishable": bool(item[3]),
                "recommended_qty": int(item[4]),
                "approved_qty": None if item[5] is None else int(item[5]),
                "override_reason": item[6],
                "unit_cost_idr": int(item[7]),
                "demand": {"p10": item[8], "p50": item[9], "p90": item[10]},
                "on_hand_at_draft": int(item[11]),
                "waste_cap_applied": bool(item[12]),
                "explainability": json.loads(item[13])["explainability"][language],
            }
            for item in items
        ],
        "warnings": [],
    }
    return detail


def list_pos(
    con: duckdb.DuckDBPyConnection,
    db: Database,
    user: CurrentUser,
    *,
    branch_id: str | None,
    status: str | None,
    page: int,
    page_size: int,
) -> dict[str, Any]:
    allowed = visible_branches(db, user)
    if branch_id is not None:
        ensure_branch_access(db, user, branch_id)
        branches = [branch_id]
    else:
        branches = allowed
    placeholders = ", ".join("?" for _ in branches) or "NULL"
    where = f" WHERE p.branch_id IN ({placeholders})"
    params: list[Any] = list(branches)
    if status is not None:
        where += " AND p.status = ?"
        params.append(status)
    total = con.execute(f"SELECT COUNT(*) FROM purchase_orders AS p{where}", params).fetchone()[0]
    rows = con.execute(
        _SUMMARY_SQL + where + _SUMMARY_GROUP + " ORDER BY p.created_at DESC, p.po_id DESC "
        "LIMIT ? OFFSET ?",
        [*params, page_size, (page - 1) * page_size],
    ).fetchall()
    items = []
    for row in rows:
        summary = _summary(row)
        summary.pop("_decision_reason")
        items.append(summary)
    return {
        "items": items,
        "page": page,
        "page_size": page_size,
        "total": int(total),
        "has_next": page * page_size < total,
    }


# ---------------------------------------------------------------------------
# Create (§3.7)
# ---------------------------------------------------------------------------
def create_draft(
    db: Database,
    store: ForecastStore,
    artifacts: ArtifactStore,
    user: CurrentUser,
    body: PurchaseOrderCreate,
    request_id: str,
    language: str,
) -> dict[str, Any]:
    ensure_branch_access(db, user, body.branch_id)
    with db.write() as con:
        existing = con.execute(
            "SELECT po_id FROM purchase_orders WHERE branch_id = ? AND status = 'draft' "
            "ORDER BY po_id LIMIT 1",
            [body.branch_id],
        ).fetchone()
        if existing is not None:
            raise ApiError(409, "DRAFT_ALREADY_EXISTS", [{"po_id": int(existing[0])}])
        requested = set(body.sku_ids) if body.sku_ids else None
        by_language = {
            lang: recommendations(
                con,
                store,
                artifacts,
                branch_id=body.branch_id,
                horizon_days=body.horizon_days,
                service_level=body.service_level,
                sku_ids=requested,
                statuses=None,
                include_daily=False,
                include_history=False,
                language=lang,
            )
            for lang in ("en", "id")
        }
        indonesian = {item["sku_id"]: item for item in by_language["id"]["items"]}
        chosen = [i for i in by_language["en"]["items"] if i["recommended_order_qty"] > 0]
        if not chosen:
            raise ApiError(422, "NOTHING_TO_ORDER")
        unit_costs = dict(con.execute("SELECT sku_id, unit_cost FROM skus").fetchall())
        po_id = con.execute(
            """
            INSERT INTO purchase_orders (branch_id, status, horizon_days, service_level,
                                         forecast_run_id, created_by, created_at)
            VALUES (?, 'draft', ?, ?, ?, ?, ?)
            RETURNING po_id
            """,
            [
                body.branch_id,
                body.horizon_days,
                body.service_level,
                by_language["en"]["model"]["run_id"],
                user.user_id,
                utc_now_naive(),
            ],
        ).fetchone()[0]
        for item in chosen:
            snapshot = {
                "explainability": {
                    "en": item["explainability"],
                    "id": indonesian[item["sku_id"]]["explainability"],
                },
                "shelf_life_cap_qty": item["_cap"],
            }
            con.execute(
                """
                INSERT INTO po_items (po_id, sku_id, recommended_qty, unit_cost, p10_demand,
                                      p50_demand, p90_demand, on_hand_at_draft,
                                      waste_cap_applied, explainability_json)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                [
                    po_id,
                    item["sku_id"],
                    item["recommended_order_qty"],
                    int(unit_costs[item["sku_id"]]),
                    item["demand"]["p10"],
                    item["demand"]["p50"],
                    item["demand"]["p90"],
                    item["on_hand_qty"],
                    item["explainability"]["waste_cap_applied"],
                    json.dumps(snapshot),
                ],
            )
        _audit(
            con,
            user,
            "po.create",
            po_id,
            None,
            None,
            {i["sku_id"]: i["recommended_order_qty"] for i in chosen},
            request_id,
        )
        return po_detail(con, user, int(po_id), language, db)


# ---------------------------------------------------------------------------
# Decide (§3.10)
# ---------------------------------------------------------------------------
def decide(
    db: Database,
    user: CurrentUser,
    po_id: int,
    body: DecisionRequest,
    request_id: str,
    language: str,
) -> dict[str, Any]:
    with db.write() as con:
        row = con.execute(
            "SELECT branch_id, status FROM purchase_orders WHERE po_id = ?", [po_id]
        ).fetchone()
        if row is None:
            raise ApiError(
                404, "NOT_FOUND", [{"field": "po_id", "issue": "unknown purchase order"}]
            )
        branch_id, status = row
        if branch_id not in visible_branches(db, user):
            raise ApiError(403, "BRANCH_ACCESS_DENIED")
        if status != "draft":
            raise ApiError(409, "PO_NOT_DRAFT")

        items = con.execute(
            """
            SELECT i.po_item_id, i.sku_id, i.recommended_qty, s.is_perishable,
                   i.explainability_json
            FROM po_items AS i JOIN skus AS s ON s.sku_id = i.sku_id
            WHERE i.po_id = ?
            ORDER BY i.po_item_id
            """,
            [po_id],
        ).fetchall()
        recommended = {int(r[0]): int(r[2]) for r in items}

        reason: str | None
        if body.decision == "approve":
            if body.items is not None:
                raise ApiError(
                    422, "VALIDATION_ERROR", [{"field": "items", "issue": "omit for approve"}]
                )
            reason = (body.override_reason or "").strip() or None
            if reason is not None and len(reason) > REASON_MAX:
                raise ApiError(
                    422,
                    "VALIDATION_ERROR",
                    [{"field": "override_reason", "issue": f"at most {REASON_MAX} characters"}],
                )
            approved = dict(recommended)
            item_reasons: dict[int, str] = {}
        elif body.decision == "reject":
            reason = _check_reason(body.override_reason, "override_reason")
            if body.items is not None:
                raise ApiError(
                    422, "VALIDATION_ERROR", [{"field": "items", "issue": "omit for reject"}]
                )
            approved = {}
            item_reasons = {}
        else:  # modify
            reason = _check_reason(body.override_reason, "override_reason")
            if not body.items:
                raise ApiError(
                    422, "VALIDATION_ERROR", [{"field": "items", "issue": "required for modify"}]
                )
            seen: set[int] = set()
            problems = []
            for index, change in enumerate(body.items):
                if change.po_item_id not in recommended:
                    problems.append({"field": f"items.{index}.po_item_id", "issue": "unknown"})
                if change.po_item_id in seen:
                    problems.append({"field": f"items.{index}.po_item_id", "issue": "duplicate"})
                seen.add(change.po_item_id)
            if problems:
                raise ApiError(422, "VALIDATION_ERROR", problems)
            approved = dict(recommended)
            item_reasons = {}
            for index, change in enumerate(body.items):
                approved[change.po_item_id] = change.approved_qty
                if change.approved_qty != recommended[change.po_item_id]:
                    item_reasons[change.po_item_id] = (
                        _check_reason(change.override_reason, f"items.{index}.override_reason")
                        if change.override_reason is not None
                        else reason
                    )
            if approved == recommended:
                raise ApiError(422, "MODIFY_WITHOUT_CHANGES")

        now = utc_now_naive()
        warnings = []
        if body.decision != "reject":
            for po_item_id, sku_id, _, is_perishable, snapshot_json in items:
                qty = approved[int(po_item_id)]
                con.execute(
                    "UPDATE po_items SET approved_qty = ?, override_reason = ? "
                    "WHERE po_item_id = ?",
                    [qty, item_reasons.get(int(po_item_id)), po_item_id],
                )
                if qty > 0:
                    con.execute(
                        "UPDATE inventory_snapshots SET on_order_qty = on_order_qty + ? "
                        "WHERE branch_id = ? AND sku_id = ?",
                        [qty, branch_id, sku_id],
                    )
                cap = json.loads(snapshot_json).get("shelf_life_cap_qty")
                if is_perishable and cap is not None and qty > cap + 1e-9:
                    warnings.append(
                        {
                            "code": "ABOVE_SHELF_LIFE_CAP",
                            "po_item_id": int(po_item_id),
                            "message": message("ABOVE_SHELF_LIFE_CAP", language),
                        }
                    )
        con.execute(
            """
            UPDATE purchase_orders
            SET status = ?, decision = ?, decision_reason = ?, decided_by = ?, decided_at = ?
            WHERE po_id = ?
            """,
            [
                "rejected" if body.decision == "reject" else "approved",
                body.decision,
                reason,
                user.user_id,
                now,
                po_id,
            ],
        )
        _audit(
            con,
            user,
            f"po.{body.decision}",
            po_id,
            reason,
            {str(k): v for k, v in recommended.items()},
            {str(k): approved.get(k, 0) for k in recommended},
            request_id,
        )
        detail = po_detail(con, user, po_id, language, db)
    detail["warnings"] = warnings
    return detail
