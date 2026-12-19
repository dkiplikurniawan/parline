"""Inventory views, branch exception overview and idempotent stock-count sync.

API_CONTRACT §3.3 (branches), §3.4 (inventory) and §3.5 (batch stock counts, §2.3 sync).
"""

from __future__ import annotations

import json
from datetime import UTC, datetime
from typing import Any

import duckdb

from app.auth import CurrentUser, visible_branches
from app.db import Database
from app.errors import ApiError
from app.schemas import StockCountBatch, StockCountEvent
from app.services.forecast_service import (
    STATUS_ORDER,
    ForecastStore,
    branch_risk,
    business_dates,
    inventory_status,
    load_branch_items,
)

MAX_BATCH_EVENTS = 100


def utc(value: datetime | None) -> datetime | None:
    """Database timestamps are naive UTC; return them timezone-aware for ISO 'Z' output."""
    if value is None:
        return None
    return value.replace(tzinfo=UTC) if value.tzinfo is None else value.astimezone(UTC)


def utc_now_naive() -> datetime:
    return datetime.now(UTC).replace(tzinfo=None, microsecond=0)


def _last_counts(con: duckdb.DuckDBPyConnection, branch_id: str) -> dict[str, datetime]:
    rows = con.execute(
        """
        SELECT sku_id, MAX(counted_at)
        FROM stock_count_events
        WHERE branch_id = ? AND status = 'accepted'
        GROUP BY sku_id
        """,
        [branch_id],
    ).fetchall()
    return {sku: utc(ts) for sku, ts in rows}


# ---------------------------------------------------------------------------
# Inventory (§3.4)
# ---------------------------------------------------------------------------
def inventory_page(
    con: duckdb.DuckDBPyConnection,
    store: ForecastStore,
    *,
    branch_id: str,
    q: str | None,
    barcode: str | None,
    statuses: set[str] | None,
    category: str | None,
    perishable: bool | None,
    sort: str,
    page: int,
    page_size: int,
) -> dict[str, Any]:
    items, _, source = load_branch_items(con, store, branch_id, require_forecasts=False)
    _, as_of = business_dates(con)
    last_counts = _last_counts(con, branch_id)
    rows = []
    for item in items:
        status, reason, cover = inventory_status(item)
        rows.append(
            {
                "sku_id": item.sku_id,
                "name": item.name,
                "category": item.category,
                "unit": item.unit,
                "barcode": item.barcode,
                "is_perishable": item.is_perishable,
                "shelf_life_days": item.shelf_life_days,
                "lead_time_days": item.lead_time_days,
                "min_order_qty": item.min_order_qty,
                "on_hand_qty": item.on_hand_qty,
                "on_order_qty": item.on_order_qty,
                "version": item.version,
                "status": status,
                "status_reason_code": reason,
                "days_of_cover": round(cover, 1),
                "avg_daily_demand_p50": round(item.avg_daily_demand, 1),
                "earliest_expiry_date": item.earliest_expiry_date,
                "expiring_soon_qty": item.expiring_soon_qty,
                "last_counted_at": last_counts.get(item.sku_id),
                "updated_at": utc(item.updated_at),
            }
        )
    counts = {status: 0 for status in ("critical", "low", "healthy", "overstock")}
    for row in rows:
        counts[row["status"]] += 1

    if barcode is not None:
        selected = [row for row in rows if row["barcode"] == barcode]
    else:
        selected = rows
        if q:
            needle = q.strip().lower()
            selected = [
                r for r in selected if needle in r["name"].lower() or needle in r["sku_id"].lower()
            ]
        if statuses:
            selected = [r for r in selected if r["status"] in statuses]
        if category:
            selected = [r for r in selected if r["category"] == category]
        if perishable is not None:
            selected = [r for r in selected if r["is_perishable"] == perishable]
    if sort == "name":
        selected.sort(key=lambda r: (r["name"].lower(), r["sku_id"]))
    elif sort == "days_of_cover":
        selected.sort(key=lambda r: (r["days_of_cover"], r["sku_id"]))
    else:  # urgency: status precedence, then lowest cover
        selected.sort(key=lambda r: (STATUS_ORDER[r["status"]], r["days_of_cover"], r["sku_id"]))

    total = len(selected)
    start = (page - 1) * page_size
    return {
        "items": selected[start : start + page_size],
        "page": page,
        "page_size": page_size,
        "total": total,
        "has_next": start + page_size < total,
        "meta": {
            "branch_id": branch_id,
            "as_of": as_of,
            "status_counts": counts,
            "demand_source": source,
        },
    }


# ---------------------------------------------------------------------------
# Branch overview (§3.3)
# ---------------------------------------------------------------------------
def branch_overview(
    con: duckdb.DuckDBPyConnection, store: ForecastStore, branch_ids: list[str]
) -> dict[str, Any]:
    _, as_of = business_dates(con)
    info = {
        row[0]: row
        for row in con.execute(
            "SELECT branch_id, name, store_format, city_label FROM branches"
        ).fetchall()
    }
    drafts = dict(
        con.execute(
            "SELECT branch_id, COUNT(*) FROM purchase_orders WHERE status = 'draft' "
            "GROUP BY branch_id"
        ).fetchall()
    )
    last_counts = dict(
        con.execute(
            "SELECT branch_id, MAX(received_at) FROM stock_count_events "
            "WHERE status = 'accepted' GROUP BY branch_id"
        ).fetchall()
    )
    summaries = []
    for branch_id in branch_ids:
        items, _, _ = load_branch_items(con, store, branch_id, require_forecasts=False)
        statuses = [inventory_status(item)[0] for item in items]
        stockout_risk, expiry_risk = branch_risk(items)
        if max(stockout_risk, expiry_risk) <= 0:
            primary = "none"
        else:
            primary = "stockout" if stockout_risk >= expiry_risk else "expiry"
        _, name, store_format, city_label = info[branch_id]
        summaries.append(
            {
                "branch_id": branch_id,
                "name": name,
                "store_format": store_format,
                "city_label": city_label,
                "exceptions": {
                    "critical": statuses.count("critical"),
                    "low": statuses.count("low"),
                    "overstock": statuses.count("overstock"),
                    "expiring_soon_skus": sum(
                        1 for item in items if item.is_perishable and item.expiring_soon_qty > 0
                    ),
                },
                "risk": {
                    "stockout_risk_idr": stockout_risk,
                    "expiry_risk_idr": expiry_risk,
                    "primary_risk": primary,
                },
                "open_po_drafts": int(drafts.get(branch_id, 0)),
                "last_count_at": utc(last_counts.get(branch_id)),
            }
        )
    summaries.sort(
        key=lambda s: (
            -max(s["risk"]["stockout_risk_idr"], s["risk"]["expiry_risk_idr"]),
            s["branch_id"],
        )
    )
    return {"as_of": as_of, "items": summaries}


# ---------------------------------------------------------------------------
# Batch stock counts (§3.5)
# ---------------------------------------------------------------------------
def _snapshot(con: duckdb.DuckDBPyConnection, branch_id: str, sku_id: str) -> dict[str, Any]:
    row = con.execute(
        """
        SELECT i.on_hand_qty, i.version, i.updated_at, u.username, i.source,
               i.expiring_soon_qty, i.earliest_expiry_date
        FROM inventory_snapshots AS i
        LEFT JOIN users AS u ON u.user_id = i.updated_by
        WHERE i.branch_id = ? AND i.sku_id = ?
        """,
        [branch_id, sku_id],
    ).fetchone()
    if row is None:
        raise ApiError(404, "NOT_FOUND", [{"field": "sku_id", "issue": sku_id}])
    return {
        "on_hand_qty": int(row[0]),
        "version": int(row[1]),
        "updated_at": utc(row[2]),
        "updated_by": row[3],
        "source": row[4],
        "_expiring_soon_qty": int(row[5]),
        "_earliest_expiry_date": row[6],
    }


def _public(snapshot: dict[str, Any]) -> dict[str, Any]:
    return {k: v for k, v in snapshot.items() if not k.startswith("_")}


def validate_batch(db: Database, user: CurrentUser, batch: StockCountBatch) -> None:
    """Whole-batch checks: size, unknown SKUs / branches (422) and branch access (403)."""
    if len(batch.events) > MAX_BATCH_EVENTS:
        raise ApiError(
            422,
            "BATCH_TOO_LARGE",
            [{"field": "events", "issue": f"at most {MAX_BATCH_EVENTS} events per batch"}],
        )
    with db.read() as con:
        skus = {r[0] for r in con.execute("SELECT sku_id FROM skus WHERE is_active").fetchall()}
        branches = {
            r[0] for r in con.execute("SELECT branch_id FROM branches WHERE is_active").fetchall()
        }
    problems = []
    for index, event in enumerate(batch.events):
        if event.sku_id not in skus:
            problems.append({"field": f"events.{index}.sku_id", "issue": "unknown SKU"})
        if event.branch_id not in branches:
            problems.append({"field": f"events.{index}.branch_id", "issue": "unknown branch"})
    if problems:
        raise ApiError(422, "VALIDATION_ERROR", problems)
    allowed = set(visible_branches(db, user))
    if any(event.branch_id not in allowed for event in batch.events):
        raise ApiError(403, "BRANCH_ACCESS_DENIED")


def _apply_event(
    con: duckdb.DuckDBPyConnection,
    user: CurrentUser,
    device_id: str | None,
    event: StockCountEvent,
    request_id: str,
) -> dict[str, Any]:
    event_id = str(event.client_event_id)
    now = utc_now_naive()
    stored = con.execute(
        "SELECT status, sku_id, branch_id FROM stock_count_events WHERE client_event_id = ?",
        [event_id],
    ).fetchone()
    if stored is not None:  # step 1: replay of an event the server already has
        con.execute(
            "UPDATE stock_count_events SET replay_count = replay_count + 1, "
            "last_replayed_at = ? WHERE client_event_id = ?",
            [now, event_id],
        )
        return {
            "client_event_id": event.client_event_id,
            "status": "duplicate",
            "original_status": stored[0],
            "sku_id": stored[1],
            "server_snapshot": _public(_snapshot(con, stored[2], stored[1])),
        }

    current = _snapshot(con, event.branch_id, event.sku_id)
    counted_at = event.counted_at.astimezone(UTC).replace(tzinfo=None)
    common = [
        event_id,
        event.branch_id,
        event.sku_id,
        user.user_id,
        device_id,
        event.counted_qty,
        event.base_version,
        current["version"],
    ]
    supersedes = str(event.supersedes_client_event_id) if event.supersedes_client_event_id else None
    insert = """
        INSERT INTO stock_count_events (client_event_id, branch_id, sku_id, user_id, device_id,
            counted_qty, base_version, server_version_at_receipt, resulting_version, status,
            resolution, supersedes_client_event_id, counted_at, received_at, note)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """
    if event.base_version != current["version"]:  # step 3: stale base version
        con.execute(
            insert,
            [*common, None, "conflict", event.resolution, supersedes, counted_at, now, event.note],
        )
        return {
            "client_event_id": event.client_event_id,
            "status": "conflict",
            "sku_id": event.sku_id,
            "your_counted_qty": event.counted_qty,
            "your_base_version": event.base_version,
            "server_snapshot": _public(current),
        }

    # step 2: the device saw the latest version, so the count wins
    new_version = current["version"] + 1
    decrease = current["on_hand_qty"] - event.counted_qty
    expiring = current["_expiring_soon_qty"]
    if decrease > 0:  # oldest (soonest-expiring) units are assumed sold first
        expiring = max(0, expiring - decrease)
    expiring = min(expiring, event.counted_qty)
    earliest = current["_earliest_expiry_date"] if event.counted_qty > 0 else None
    con.execute(
        """
        UPDATE inventory_snapshots
        SET on_hand_qty = ?, version = ?, expiring_soon_qty = ?, earliest_expiry_date = ?,
            source = 'stock_count', updated_at = ?, updated_by = ?
        WHERE branch_id = ? AND sku_id = ?
        """,
        [
            event.counted_qty,
            new_version,
            expiring,
            earliest,
            now,
            user.user_id,
            event.branch_id,
            event.sku_id,
        ],
    )
    con.execute(
        insert,
        [
            *common,
            new_version,
            "accepted",
            event.resolution,
            supersedes,
            counted_at,
            now,
            event.note,
        ],
    )
    if event.resolution == "keep_mine":
        reason = (event.note or "").strip() or (
            f"Kept the device count; supersedes conflicted event {supersedes}"
        )
        con.execute(
            """
            INSERT INTO audit_logs (actor_user_id, actor_role, action, entity_type, entity_id,
                                    reason, before_json, after_json, request_id)
            VALUES (?, ?, 'stock_count.keep_mine', 'inventory_snapshot', ?, ?, ?, ?, ?)
            """,
            [
                user.user_id,
                user.role,
                f"{event.branch_id}:{event.sku_id}",
                reason,
                json.dumps({"on_hand_qty": current["on_hand_qty"], "version": current["version"]}),
                json.dumps({"on_hand_qty": event.counted_qty, "version": new_version}),
                request_id,
            ],
        )
    return {
        "client_event_id": event.client_event_id,
        "status": "accepted",
        "sku_id": event.sku_id,
        "server_snapshot": _public(_snapshot(con, event.branch_id, event.sku_id)),
    }


def apply_batch(
    db: Database, user: CurrentUser, batch: StockCountBatch, request_id: str
) -> dict[str, Any]:
    validate_batch(db, user, batch)
    results = []
    for event in batch.events:  # in array order; each event is its own transaction
        with db.write() as con:
            results.append(_apply_event(con, user, batch.device_id, event, request_id))
    summary = {"accepted": 0, "duplicate": 0, "conflict": 0}
    for result in results:
        summary[result["status"]] += 1
    return {"results": results, "summary": summary}
