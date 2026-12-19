"""API tests: contract shapes, auth and roles, offline sync, PO lifecycle, KPIs, OpenAPI.

The session fixture copies the simulated test database, writes a small production forecast
run into it (all 250 series, reduced LightGBM settings) and serves it through the real app.
"""

from __future__ import annotations

import json
import shutil
import time
import uuid
from collections.abc import Iterator
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any

import duckdb
import jwt
import pytest
from fastapi.testclient import TestClient

from app.config import Settings
from app.export_openapi import OPENAPI_PATH, render
from app.main import create_app
from tests.conftest import TEST_DEMO_PASSWORD

SECRET = "test-secret-key-for-parline-api-tests-0001"
ALLOWED_ORIGIN = "http://localhost:8501"
BRANCHES = ["BR01", "BR02", "BR03", "BR04", "BR05"]


# ---------------------------------------------------------------------------
# Fixtures
# ---------------------------------------------------------------------------
def make_settings(db_path: Path, artifacts: Path) -> Settings:
    return Settings(
        PARLINE_DB_PATH=str(db_path),
        PARLINE_ARTIFACTS_DIR=str(artifacts),
        JWT_SECRET_KEY=SECRET,
        CORS_ORIGINS=ALLOWED_ORIGIN,
        DB_LOCK_TIMEOUT_SECONDS=10,
    )


@pytest.fixture(scope="session")
def client(api_paths: tuple[Path, Path]) -> Iterator[TestClient]:
    app = create_app(make_settings(*api_paths))
    with TestClient(app, raise_server_exceptions=False) as test_client:
        yield test_client


@pytest.fixture(scope="session")
def db_path(api_paths: tuple[Path, Path]) -> Path:
    return api_paths[0]


def login(client: TestClient, username: str) -> dict[str, str]:
    response = client.post(
        "/api/v1/auth/login", json={"username": username, "password": TEST_DEMO_PASSWORD}
    )
    assert response.status_code == 200, response.text
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


@pytest.fixture(scope="session")
def staff(client: TestClient) -> dict[str, str]:
    return login(client, "staff.central")  # BR01


@pytest.fixture(scope="session")
def manager(client: TestClient) -> dict[str, str]:
    return login(client, "manager.area1")


def query(db_path: Path, sql: str, params: list[Any] | None = None) -> list[tuple]:
    con = duckdb.connect(str(db_path))
    try:
        return con.execute(sql, params or []).fetchall()
    finally:
        con.close()


def assert_error(response: Any, status: int, code: str) -> dict[str, Any]:
    assert response.status_code == status, response.text
    body = response.json()
    assert set(body) == {"error"}
    error = body["error"]
    assert set(error) == {"code", "message", "details", "request_id"}
    assert error["code"] == code
    assert error["message"]
    assert error["request_id"] == response.headers["x-request-id"]
    return error


def inventory(client: TestClient, headers: dict[str, str], branch: str) -> dict[str, Any]:
    response = client.get(
        f"/api/v1/branches/{branch}/inventory", params={"page_size": 100}, headers=headers
    )
    assert response.status_code == 200, response.text
    return response.json()


def event(item: dict[str, Any], branch: str, qty: int, **extra: Any) -> dict[str, Any]:
    return {
        "client_event_id": str(uuid.uuid4()),
        "branch_id": branch,
        "sku_id": item["sku_id"],
        "counted_qty": qty,
        "base_version": item["version"],
        "counted_at": "2026-12-01T01:00:00Z",
        **extra,
    }


# ---------------------------------------------------------------------------
# Health, request id, CORS, error envelope
# ---------------------------------------------------------------------------
def test_health_reports_ready_simulated_data(client: TestClient) -> None:
    response = client.get("/health")
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "ok" and body["database"] == "ok"
    assert body["artifacts"] == {"metrics_json": True, "production_forecast": True}
    assert body["data"]["is_simulated"] is True
    assert body["data"]["business_as_of_date"] == "2026-12-01"
    uuid.UUID(response.headers["x-request-id"])


def test_request_id_is_echoed_when_safe_and_replaced_when_not(client: TestClient) -> None:
    echoed = client.get("/health", headers={"X-Request-ID": "mobile-req-42"})
    assert echoed.headers["x-request-id"] == "mobile-req-42"
    unsafe = client.get("/health", headers={"X-Request-ID": "bad id with spaces <script>"})
    uuid.UUID(unsafe.headers["x-request-id"])
    error = assert_error(
        client.get("/api/v1/branches", headers={"X-Request-ID": "trace-7"}), 401, "UNAUTHORIZED"
    )
    assert error["request_id"] == "trace-7"


def test_health_degrades_without_artifacts_and_fails_without_database(
    api_paths: tuple[Path, Path], tmp_path: Path
) -> None:
    db_path, _ = api_paths
    with TestClient(create_app(make_settings(db_path, tmp_path / "empty"))) as degraded:
        body = degraded.get("/health").json()
        assert body["status"] == "degraded"
        assert body["artifacts"] == {"metrics_json": False, "production_forecast": True}
    with TestClient(create_app(make_settings(tmp_path / "missing.duckdb", tmp_path))) as down:
        response = down.get("/health")
        assert response.status_code == 503
        assert response.json()["status"] == "unavailable"
        assert_error(  # a request that needs the database reports 503, not 500
            down.post("/api/v1/auth/login", json={"username": "a", "password": "b"}),
            503,
            "SERVICE_UNAVAILABLE",
        )


def test_unexpected_errors_return_the_envelope_without_internals(
    api_paths: tuple[Path, Path],
) -> None:
    app = create_app(make_settings(*api_paths))

    def explode() -> None:
        raise RuntimeError("secret internal detail")

    app.add_api_route("/boom", explode)
    with TestClient(app, raise_server_exceptions=False) as boom_client:
        response = boom_client.get("/boom", headers={"Accept-Language": "id"})
    error = assert_error(response, 500, "INTERNAL_ERROR")
    assert "secret internal detail" not in response.text
    assert error["message"] != "INTERNAL_ERROR"


def test_cors_allows_only_configured_origins(client: TestClient) -> None:
    preflight = {
        "Access-Control-Request-Method": "GET",
        "Access-Control-Request-Headers": "Authorization",
    }
    allowed = client.options("/api/v1/branches", headers={"Origin": ALLOWED_ORIGIN, **preflight})
    assert allowed.headers.get("access-control-allow-origin") == ALLOWED_ORIGIN
    denied = client.options(
        "/api/v1/branches", headers={"Origin": "https://evil.example", **preflight}
    )
    assert "access-control-allow-origin" not in denied.headers


def test_unknown_route_and_validation_errors_use_the_envelope(
    client: TestClient, staff: dict[str, str]
) -> None:
    assert_error(client.get("/api/v1/nope", headers=staff), 404, "NOT_FOUND")
    error = assert_error(
        client.get("/api/v1/branches/BR01/inventory?page_size=500", headers=staff),
        422,
        "VALIDATION_ERROR",
    )
    assert error["details"][0]["field"] == "page_size"


# ---------------------------------------------------------------------------
# Auth
# ---------------------------------------------------------------------------
def test_login_issues_an_eight_hour_jwt_for_demo_accounts(client: TestClient) -> None:
    response = client.post(
        "/api/v1/auth/login",
        json={"username": "manager.area1", "password": TEST_DEMO_PASSWORD},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["token_type"] == "bearer" and body["expires_in"] == 8 * 3600
    assert body["user"]["is_demo"] is True and body["user"]["role"] == "area_manager"
    claims = jwt.decode(body["access_token"], SECRET, algorithms=["HS256"])
    assert claims["sub"] == str(body["user"]["user_id"])
    assert claims["exp"] - claims["iat"] == 8 * 3600
    assert {"username", "role", "branch_id", "area_code", "is_demo"} <= set(claims)
    me = client.get("/api/v1/auth/me", headers={"Authorization": f"Bearer {body['access_token']}"})
    assert me.json() == body["user"]


def test_login_failures_are_indistinguishable(client: TestClient) -> None:
    wrong = client.post(
        "/api/v1/auth/login", json={"username": "staff.central", "password": "nope"}
    )
    unknown = client.post("/api/v1/auth/login", json={"username": "ghost.user", "password": "nope"})
    first = assert_error(wrong, 401, "INVALID_CREDENTIALS")
    second = assert_error(unknown, 401, "INVALID_CREDENTIALS")
    assert first["message"] == second["message"]
    assert_error(client.post("/api/v1/auth/login", json={"username": "x"}), 422, "VALIDATION_ERROR")


@pytest.mark.parametrize(
    "token",
    [
        jwt.encode({"sub": "1", "role": "branch_staff", "iat": 1, "exp": 2}, SECRET, "HS256"),
        jwt.encode(
            {
                "sub": "1",
                "role": "area_manager",
                "iat": int(time.time()),
                "exp": int(time.time()) + 600,
            },
            "a-different-secret-key-that-is-long-enough",
            "HS256",
        ),
        "not-a-jwt",
    ],
    ids=["expired", "wrong-signature", "malformed"],
)
def test_invalid_tokens_are_rejected(client: TestClient, token: str) -> None:
    response = client.get(
        "/api/v1/branches", headers={"Authorization": f"Bearer {token}", "Accept-Language": "id"}
    )
    error = assert_error(response, 401, "UNAUTHORIZED")
    assert response.headers["www-authenticate"] == "Bearer"
    english = client.get("/api/v1/branches").json()["error"]["message"]
    assert error["message"] != english  # localised by Accept-Language


# ---------------------------------------------------------------------------
# Branches and inventory
# ---------------------------------------------------------------------------
def test_branch_overview_is_scoped_and_sorted_by_risk(
    client: TestClient, staff: dict[str, str], manager: dict[str, str]
) -> None:
    own = client.get("/api/v1/branches", headers=staff).json()
    assert [b["branch_id"] for b in own["items"]] == ["BR01"]
    everything = client.get("/api/v1/branches", headers=manager).json()
    assert everything["as_of"] == "2026-12-01"
    assert sorted(b["branch_id"] for b in everything["items"]) == BRANCHES
    urgency = [
        max(b["risk"]["stockout_risk_idr"], b["risk"]["expiry_risk_idr"])
        for b in everything["items"]
    ]
    assert urgency == sorted(urgency, reverse=True)
    for branch in everything["items"]:
        risk = branch["risk"]
        expected = "stockout" if risk["stockout_risk_idr"] >= risk["expiry_risk_idr"] else "expiry"
        if max(risk["stockout_risk_idr"], risk["expiry_risk_idr"]) == 0:
            expected = "none"
        assert risk["primary_risk"] == expected


def test_inventory_status_counts_filters_and_status_rules(
    client: TestClient, staff: dict[str, str]
) -> None:
    page = inventory(client, staff, "BR01")
    meta = page["meta"]
    assert meta["demand_source"] == "forecast" and meta["as_of"] == "2026-12-01"
    assert sum(meta["status_counts"].values()) == page["total"] == 50
    reasons = {
        "critical": {"OUT_OF_STOCK", "COVER_BELOW_LEAD_TIME"},
        "low": {"COVER_BELOW_SAFETY"},
        "overstock": {"SELL_THROUGH_EXCEEDS_SHELF_LIFE", "EXPIRING_SOON", "EXCESS_COVER"},
        "healthy": {"OK"},
    }
    for item in page["items"]:
        assert item["status_reason_code"] in reasons[item["status"]]
        assert (item["on_hand_qty"] == 0) == (item["status_reason_code"] == "OUT_OF_STOCK")
        if item["status_reason_code"] in {"SELL_THROUGH_EXCEEDS_SHELF_LIFE", "EXPIRING_SOON"}:
            assert item["is_perishable"]
        assert item["updated_at"].endswith("Z")
    order = {"critical": 0, "low": 1, "overstock": 2, "healthy": 3}
    keys = [(order[i["status"]], i["days_of_cover"]) for i in page["items"]]
    assert keys == sorted(keys)  # default sort: urgency

    critical = client.get(
        "/api/v1/branches/BR01/inventory",
        params={"status": ["critical", "low"], "page_size": 100},
        headers=staff,
    ).json()
    assert critical["total"] == meta["status_counts"]["critical"] + meta["status_counts"]["low"]
    by_name = client.get(
        "/api/v1/branches/BR01/inventory", params={"sort": "name", "page_size": 5}, headers=staff
    ).json()
    names = [i["name"].lower() for i in by_name["items"]]
    assert names == sorted(names) and by_name["has_next"] is True


def test_barcode_lookup_returns_zero_or_one_item(client: TestClient, staff: dict[str, str]) -> None:
    item = inventory(client, staff, "BR01")["items"][3]
    found = client.get(
        "/api/v1/branches/BR01/inventory",
        params={"barcode": item["barcode"], "status": "healthy", "q": "zzz"},
        headers=staff,
    ).json()
    assert [i["sku_id"] for i in found["items"]] == [item["sku_id"]]  # other filters ignored
    missing = client.get(
        "/api/v1/branches/BR01/inventory", params={"barcode": "0000000000000"}, headers=staff
    )
    assert missing.status_code == 200 and missing.json()["items"] == []
    assert_error(
        client.get("/api/v1/branches/BR01/inventory?barcode=12ab", headers=staff),
        422,
        "VALIDATION_ERROR",
    )


def test_branch_access_rules(
    client: TestClient, staff: dict[str, str], manager: dict[str, str]
) -> None:
    assert_error(
        client.get("/api/v1/branches/BR02/inventory", headers=staff), 403, "BRANCH_ACCESS_DENIED"
    )
    assert_error(client.get("/api/v1/branches/BR99/inventory", headers=manager), 404, "NOT_FOUND")
    assert client.get("/api/v1/branches/BR02/inventory", headers=manager).status_code == 200


# ---------------------------------------------------------------------------
# Offline stock-count sync (§2.3, §3.5)
# ---------------------------------------------------------------------------
def test_stock_count_accept_duplicate_and_conflict(
    client: TestClient, staff: dict[str, str], db_path: Path
) -> None:
    items = inventory(client, staff, "BR01")["items"]
    item = next(i for i in items if i["sku_id"] == "SKU010")
    first = event(item, "BR01", item["on_hand_qty"] + 4)
    stale = event(item, "BR01", 1)  # same base version, arrives second
    response = client.post(
        "/api/v1/stock-counts/batch",
        json={"device_id": "test-device", "events": [first, first, stale]},
        headers=staff,
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["summary"] == {"accepted": 1, "duplicate": 1, "conflict": 1}
    accepted, duplicate, conflict = body["results"]
    assert accepted["status"] == "accepted"
    assert accepted["server_snapshot"]["version"] == item["version"] + 1
    assert accepted["server_snapshot"]["on_hand_qty"] == item["on_hand_qty"] + 4
    assert accepted["server_snapshot"]["source"] == "stock_count"
    assert accepted["server_snapshot"]["updated_by"] == "staff.central"
    assert duplicate["status"] == "duplicate" and duplicate["original_status"] == "accepted"
    assert conflict["status"] == "conflict"
    assert conflict["your_counted_qty"] == 1 and conflict["your_base_version"] == item["version"]
    assert conflict["server_snapshot"]["version"] == item["version"] + 1

    # Replaying the whole outbox (e.g. after a lost response) changes nothing.
    replay = client.post(
        "/api/v1/stock-counts/batch", json={"events": [first, stale]}, headers=staff
    ).json()
    assert [r["status"] for r in replay["results"]] == ["duplicate", "duplicate"]
    assert [r["original_status"] for r in replay["results"]] == ["accepted", "conflict"]
    after = next(i for i in inventory(client, staff, "BR01")["items"] if i["sku_id"] == "SKU010")
    assert after["version"] == item["version"] + 1
    assert after["on_hand_qty"] == item["on_hand_qty"] + 4
    assert after["last_counted_at"] is not None
    replays = query(
        db_path,
        "SELECT replay_count FROM stock_count_events WHERE client_event_id = ?",
        [first["client_event_id"]],
    )
    assert replays == [(2,)]

    # The user resolves the conflict by keeping their count: accepted and audited.
    keep = event(
        after,
        "BR01",
        1,
        resolution="keep_mine",
        supersedes_client_event_id=stale["client_event_id"],
        note="Recounted the shelf twice",
    )
    resolved = client.post(
        "/api/v1/stock-counts/batch", json={"events": [keep]}, headers=staff
    ).json()
    assert resolved["results"][0]["status"] == "accepted"
    assert resolved["results"][0]["server_snapshot"]["on_hand_qty"] == 1
    audit = query(
        db_path,
        "SELECT action, reason FROM audit_logs WHERE action = 'stock_count.keep_mine' "
        "AND entity_id = 'BR01:SKU010'",
    )
    assert audit == [("stock_count.keep_mine", "Recounted the shelf twice")]


def test_concurrent_replays_of_one_event_apply_it_once(
    client: TestClient, manager: dict[str, str]
) -> None:
    item = next(i for i in inventory(client, manager, "BR04")["items"] if i["sku_id"] == "SKU020")
    payload = {"events": [event(item, "BR04", item["on_hand_qty"] + 2)]}

    def send(_: int) -> str:
        response = client.post("/api/v1/stock-counts/batch", json=payload, headers=manager)
        assert response.status_code == 200, response.text
        return response.json()["results"][0]["status"]

    with ThreadPoolExecutor(max_workers=6) as pool:
        statuses = sorted(pool.map(send, range(6)))
    assert statuses == ["accepted"] + ["duplicate"] * 5
    after = next(i for i in inventory(client, manager, "BR04")["items"] if i["sku_id"] == "SKU020")
    assert after["version"] == item["version"] + 1


def test_invalid_batches_are_rejected_whole(
    client: TestClient, staff: dict[str, str], db_path: Path
) -> None:
    item = inventory(client, staff, "BR01")["items"][0]
    before = query(db_path, "SELECT COUNT(*) FROM stock_count_events")[0][0]
    good = event(item, "BR01", 5)
    unknown_sku = {**event(item, "BR01", 5), "sku_id": "SKU999"}
    error = assert_error(
        client.post(
            "/api/v1/stock-counts/batch", json={"events": [good, unknown_sku]}, headers=staff
        ),
        422,
        "VALIDATION_ERROR",
    )
    assert error["details"] == [{"field": "events.1.sku_id", "issue": "unknown SKU"}]
    other_branch = event(item, "BR02", 5)
    assert_error(
        client.post(
            "/api/v1/stock-counts/batch", json={"events": [good, other_branch]}, headers=staff
        ),
        403,
        "BRANCH_ACCESS_DENIED",
    )
    too_many = [event(item, "BR01", 5) for _ in range(101)]
    assert_error(
        client.post("/api/v1/stock-counts/batch", json={"events": too_many}, headers=staff),
        422,
        "BATCH_TOO_LARGE",
    )
    half_resolution = event(item, "BR01", 5, resolution="keep_mine")
    assert_error(
        client.post(
            "/api/v1/stock-counts/batch", json={"events": [half_resolution]}, headers=staff
        ),
        422,
        "VALIDATION_ERROR",
    )
    assert query(db_path, "SELECT COUNT(*) FROM stock_count_events")[0][0] == before


# ---------------------------------------------------------------------------
# Recommendations (§2.2, §3.6)
# ---------------------------------------------------------------------------
def test_recommendations_follow_the_contract(client: TestClient, staff: dict[str, str]) -> None:
    response = client.get(
        "/api/v1/forecasts/recommendations", params={"branch_id": "BR01"}, headers=staff
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["is_simulated"] is True and body["as_of"] == "2026-12-01"
    model = body["model"]
    assert model["model_name"] == "lgbm_conformal" and model["run_id"] == "production-20261201"
    assert model["calibration_window"] == {"start": "2026-10-20", "end": "2026-11-30"}
    assert model["backtest"]["source"] == "backend/artifacts/metrics.json"
    assert len(body["items"]) == 50
    order = {"critical": 0, "low": 1, "overstock": 2, "healthy": 3}
    statuses = [order[i["inventory_status"]] for i in body["items"]]
    assert statuses == sorted(statuses)
    for item in body["items"]:
        demand = item["demand"]
        assert 0 <= demand["p10"] <= demand["p50"] <= demand["p90"]
        qty = item["recommended_order_qty"]
        assert qty >= 0
        if qty > 0 and not item["explainability"]["waste_cap_applied"]:
            assert qty % item["min_order_qty"] == 0
        assert item["cost_estimate"]["order_value_idr"] >= 0
        reasons = item["explainability"]["top_reasons"]
        assert 1 <= len(reasons) <= 3
        if qty == 0 and item["on_hand_qty"] + item["on_order_qty"] > 0:
            assert reasons[0]["code"] in {"ON_HAND_COVERS", "WASTE_CAP", "MOQ_ROUNDING"}
        assert "daily" not in item or item["daily"] is None


def test_recommendation_detail_is_localised_and_has_chart_series(
    client: TestClient, staff: dict[str, str]
) -> None:
    params = {
        "branch_id": "BR01",
        "sku_id": "SKU001",
        "include_daily": "true",
        "include_history": "true",
    }
    english = client.get("/api/v1/forecasts/recommendations", params=params, headers=staff)
    indonesian = client.get(
        "/api/v1/forecasts/recommendations",
        params=params,
        headers={**staff, "Accept-Language": "id"},
    )
    en_item, id_item = english.json()["items"][0], indonesian.json()["items"][0]
    assert en_item["recommended_order_qty"] == id_item["recommended_order_qty"]
    en_reasons = en_item["explainability"]["top_reasons"]
    id_reasons = id_item["explainability"]["top_reasons"]
    assert [r["code"] for r in en_reasons] == [r["code"] for r in id_reasons]
    assert [r["message"] for r in en_reasons] != [r["message"] for r in id_reasons]
    assert len(en_item["daily"]) == en_item["lead_time_days"] + 7
    assert en_item["daily"][0]["date"] == "2026-12-01"
    assert len(en_item["history"]) == 28 and en_item["history"][-1]["date"] == "2026-11-30"


def test_higher_service_level_never_orders_less(
    client: TestClient, manager: dict[str, str]
) -> None:
    quantities = {}
    for level in ("0.80", "0.95"):
        body = client.get(
            "/api/v1/forecasts/recommendations",
            params={"branch_id": "BR02", "service_level": level},
            headers=manager,
        ).json()
        assert body["service_level"] == float(level)
        quantities[level] = {i["sku_id"]: i["recommended_order_qty"] for i in body["items"]}
    assert all(quantities["0.95"][sku] >= quantities["0.80"][sku] for sku in quantities["0.80"])
    assert sum(quantities["0.95"].values()) > sum(quantities["0.80"].values())


def test_recommendation_errors(client: TestClient, staff: dict[str, str]) -> None:
    base = "/api/v1/forecasts/recommendations"
    assert_error(client.get(f"{base}?branch_id=BR02", headers=staff), 403, "BRANCH_ACCESS_DENIED")
    assert_error(
        client.get(f"{base}?branch_id=BR01&sku_id=SKU999", headers=staff), 404, "NOT_FOUND"
    )
    assert_error(
        client.get(f"{base}?branch_id=BR01&service_level=0.7", headers=staff),
        422,
        "VALIDATION_ERROR",
    )
    assert_error(
        client.get(f"{base}?branch_id=BR01&horizon_days=15", headers=staff), 422, "VALIDATION_ERROR"
    )
    assert_error(client.get(base, headers=staff), 422, "VALIDATION_ERROR")


def test_without_a_production_run_inventory_falls_back_and_recommendations_fail(
    seeded_db_path: Path, tmp_path: Path
) -> None:
    db_copy = tmp_path / "no-forecasts.duckdb"
    shutil.copy(seeded_db_path, db_copy)
    with TestClient(create_app(make_settings(db_copy, tmp_path))) as fresh:
        headers = login(fresh, "staff.central")
        page = fresh.get("/api/v1/branches/BR01/inventory", headers=headers).json()
        assert page["meta"]["demand_source"] == "history_fallback"
        assert_error(
            fresh.get("/api/v1/forecasts/recommendations?branch_id=BR01", headers=headers),
            503,
            "FORECASTS_UNAVAILABLE",
        )
        assert fresh.get("/health").json()["status"] == "degraded"


# ---------------------------------------------------------------------------
# Purchase orders (§3.7-3.10)
# ---------------------------------------------------------------------------
def create_po(client: TestClient, headers: dict[str, str], branch: str, **extra: Any) -> Any:
    return client.post(
        "/api/v1/purchase-orders", json={"branch_id": branch, **extra}, headers=headers
    )


def test_staff_cannot_create_or_decide(client: TestClient, staff: dict[str, str]) -> None:
    assert_error(create_po(client, staff, "BR01"), 403, "FORBIDDEN_ROLE")
    assert_error(
        client.post(
            "/api/v1/purchase-orders/1/decision", json={"decision": "approve"}, headers=staff
        ),
        403,
        "FORBIDDEN_ROLE",
    )


def test_po_draft_snapshot_and_approval_updates_on_order(
    client: TestClient, manager: dict[str, str], db_path: Path
) -> None:
    before = {i["sku_id"]: i for i in inventory(client, manager, "BR02")["items"]}
    response = create_po(client, manager, "BR02")
    assert response.status_code == 201, response.text
    draft = response.json()
    assert draft["status"] == "draft" and draft["decision"] is None
    assert draft["forecast_run_id"] == "production-20261201"
    assert draft["item_count"] == len(draft["items"]) > 0
    assert all(item["recommended_qty"] > 0 for item in draft["items"])
    assert draft["total_recommended_value_idr"] == sum(
        i["recommended_qty"] * i["unit_cost_idr"] for i in draft["items"]
    )
    assert draft["created_at"].endswith("Z") and draft["created_by"] == "manager.area1"

    duplicate = assert_error(create_po(client, manager, "BR02"), 409, "DRAFT_ALREADY_EXISTS")
    assert duplicate["details"][0]["po_id"] == draft["po_id"]

    localized = client.get(
        f"/api/v1/purchase-orders/{draft['po_id']}", headers={**manager, "Accept-Language": "id"}
    ).json()
    first_en = draft["items"][0]["explainability"]["top_reasons"][0]
    first_id = localized["items"][0]["explainability"]["top_reasons"][0]
    assert first_en["code"] == first_id["code"] and first_en["message"] != first_id["message"]

    approved = client.post(
        f"/api/v1/purchase-orders/{draft['po_id']}/decision",
        json={"decision": "approve"},
        headers=manager,
    )
    assert approved.status_code == 200, approved.text
    body = approved.json()
    assert body["status"] == "approved" and body["decision"] == "approve"
    assert body["decided_by"] == "manager.area1" and body["warnings"] == []
    assert all(i["approved_qty"] == i["recommended_qty"] for i in body["items"])
    assert body["total_approved_value_idr"] == body["total_recommended_value_idr"]

    after = {i["sku_id"]: i for i in inventory(client, manager, "BR02")["items"]}
    for item in body["items"]:
        sku = item["sku_id"]
        assert after[sku]["on_order_qty"] == before[sku]["on_order_qty"] + item["approved_qty"]
        assert after[sku]["version"] == before[sku]["version"]  # on-order never bumps version
    audit = query(
        db_path,
        "SELECT action FROM audit_logs WHERE entity_type = 'purchase_order' AND entity_id = ? "
        "ORDER BY audit_id",
        [str(draft["po_id"])],
    )
    assert audit == [("po.create",), ("po.approve",)]
    assert_error(
        client.post(
            f"/api/v1/purchase-orders/{draft['po_id']}/decision",
            json={"decision": "reject", "override_reason": "Too late"},
            headers=manager,
        ),
        409,
        "PO_NOT_DRAFT",
    )


def test_po_modify_and_reject_rules(client: TestClient, manager: dict[str, str]) -> None:
    draft = create_po(client, manager, "BR03").json()
    url = f"/api/v1/purchase-orders/{draft['po_id']}/decision"
    perishable = next(i for i in draft["items"] if i["is_perishable"])
    change = {
        "po_item_id": perishable["po_item_id"],
        "approved_qty": perishable["recommended_qty"] + 500,
    }

    def decide(payload: dict[str, Any]) -> Any:
        return client.post(url, json=payload, headers=manager)

    assert_error(decide({"decision": "modify", "items": [change]}), 422, "OVERRIDE_REASON_REQUIRED")
    assert_error(
        decide({"decision": "modify", "override_reason": "  ok ", "items": [change]}),
        422,
        "OVERRIDE_REASON_REQUIRED",
    )
    unchanged = {
        "po_item_id": perishable["po_item_id"],
        "approved_qty": perishable["recommended_qty"],
    }
    assert_error(
        decide(
            {"decision": "modify", "override_reason": "Event this weekend", "items": [unchanged]}
        ),
        422,
        "MODIFY_WITHOUT_CHANGES",
    )
    assert_error(
        decide(
            {
                "decision": "modify",
                "override_reason": "Event this weekend",
                "items": [{"po_item_id": 999999, "approved_qty": 1}],
            }
        ),
        422,
        "VALIDATION_ERROR",
    )
    assert_error(
        decide({"decision": "reject", "override_reason": "Supplier closed", "items": [change]}),
        422,
        "VALIDATION_ERROR",
    )
    assert_error(decide({"decision": "approve", "items": [change]}), 422, "VALIDATION_ERROR")
    assert_error(
        decide(
            {
                "decision": "modify",
                "override_reason": "Event this weekend",
                "items": [{**change, "approved_qty": -1}],
            }
        ),
        422,
        "VALIDATION_ERROR",
    )

    modified = decide(
        {"decision": "modify", "override_reason": "Event this weekend", "items": [change]}
    )
    assert modified.status_code == 200, modified.text
    body = modified.json()
    assert body["decision"] == "modify" and body["decision_reason"] == "Event this weekend"
    edited = next(i for i in body["items"] if i["po_item_id"] == change["po_item_id"])
    assert edited["approved_qty"] == change["approved_qty"]
    assert edited["override_reason"] == "Event this weekend"
    assert [w["code"] for w in body["warnings"]] == ["ABOVE_SHELF_LIFE_CAP"]
    assert body["warnings"][0]["po_item_id"] == change["po_item_id"]

    second = create_po(client, manager, "BR03").json()
    rejected = client.post(
        f"/api/v1/purchase-orders/{second['po_id']}/decision",
        json={"decision": "reject", "override_reason": "Supplier closed for inventory"},
        headers=manager,
    ).json()
    assert rejected["status"] == "rejected" and rejected["total_approved_value_idr"] == 0
    assert all(i["approved_qty"] is None for i in rejected["items"])


def test_nothing_to_order_and_unknown_skus(client: TestClient, manager: dict[str, str]) -> None:
    items = client.get(
        "/api/v1/forecasts/recommendations", params={"branch_id": "BR05"}, headers=manager
    ).json()["items"]
    zero = [i["sku_id"] for i in items if i["recommended_order_qty"] == 0]
    assert zero, "the simulated data should include SKUs that need no order"
    assert_error(create_po(client, manager, "BR05", sku_ids=zero[:2]), 422, "NOTHING_TO_ORDER")
    assert_error(create_po(client, manager, "BR05", sku_ids=["SKU999"]), 404, "NOT_FOUND")
    assert_error(create_po(client, manager, "BR05", service_level=0.5), 422, "VALIDATION_ERROR")
    listed = client.get(
        "/api/v1/purchase-orders", params={"branch_id": "BR05"}, headers=manager
    ).json()
    assert listed["total"] == 0


def test_po_listing_is_scoped_for_staff(
    client: TestClient, staff: dict[str, str], manager: dict[str, str]
) -> None:
    draft = create_po(client, manager, "BR01").json()
    other = create_po(client, manager, "BR04").json()
    own = client.get("/api/v1/purchase-orders", headers=staff).json()
    assert {po["branch_id"] for po in own["items"]} == {"BR01"}
    assert draft["po_id"] in [po["po_id"] for po in own["items"]]
    assert_error(
        client.get(f"/api/v1/purchase-orders/{other['po_id']}", headers=staff),
        403,
        "BRANCH_ACCESS_DENIED",
    )
    assert_error(client.get("/api/v1/purchase-orders/987654", headers=manager), 404, "NOT_FOUND")
    drafts = client.get(
        "/api/v1/purchase-orders", params={"status": "draft"}, headers=manager
    ).json()
    assert all(po["status"] == "draft" for po in drafts["items"])
    paged = client.get("/api/v1/purchase-orders", params={"page_size": 1}, headers=manager).json()
    assert len(paged["items"]) == 1 and paged["has_next"] is (paged["total"] > 1)
    overview = {
        b["branch_id"]: b for b in client.get("/api/v1/branches", headers=manager).json()["items"]
    }
    assert overview["BR01"]["open_po_drafts"] == 1


# ---------------------------------------------------------------------------
# Analytics (§3.11)
# ---------------------------------------------------------------------------
def test_kpis_are_scoped_and_carry_provenance(
    client: TestClient, staff: dict[str, str], manager: dict[str, str], api_paths: tuple
) -> None:
    body = client.get("/api/v1/analytics/kpis", headers=manager).json()
    provenance = body["provenance"]
    assert provenance["is_simulated"] is True
    assert "Not real business results" in provenance["disclaimer"]
    assert body["window"] == {
        "start_date": "2026-11-03",
        "end_date": "2026-11-30",
        "days": 28,
        "branch_id": None,
    }
    assert [b["branch_id"] for b in body["by_branch"]] == BRANCHES
    operations = body["operations"]
    assert operations["revenue_idr"] > 0 and 0 <= operations["stockout_rate_pct"] <= 100
    assert operations["waste_cost_idr"] == sum(b["waste_cost_idr"] for b in body["by_branch"])

    metrics = json.loads((api_paths[1] / "metrics.json").read_text(encoding="utf-8"))
    assert body["model_accuracy_status"] == "ok"
    served = {m["model_name"]: m for m in body["model_accuracy"]["models"]}
    for model in metrics["models"]:
        assert served[model["model_name"]]["coverage_p90_pct"] == model["coverage_p90_pct"]
        assert served[model["model_name"]]["business_cost_idr"] == model["business_cost_idr"]

    own = client.get("/api/v1/analytics/kpis", params={"window_days": 7}, headers=staff).json()
    assert own["window"]["branch_id"] == "BR01" and own["window"]["days"] == 7
    assert [b["branch_id"] for b in own["by_branch"]] == ["BR01"]
    assert_error(
        client.get("/api/v1/analytics/kpis?branch_id=BR02", headers=staff),
        403,
        "BRANCH_ACCESS_DENIED",
    )
    assert_error(
        client.get("/api/v1/analytics/kpis?window_days=3", headers=staff), 422, "VALIDATION_ERROR"
    )


def test_kpis_without_metrics_report_unavailable(
    api_paths: tuple[Path, Path], tmp_path: Path
) -> None:
    with TestClient(create_app(make_settings(api_paths[0], tmp_path))) as bare:
        body = bare.get("/api/v1/analytics/kpis", headers=login(bare, "manager.area1")).json()
    assert body["model_accuracy"] is None and body["model_accuracy_status"] == "unavailable"


# ---------------------------------------------------------------------------
# OpenAPI
# ---------------------------------------------------------------------------
def test_openapi_export_is_up_to_date_and_covers_the_contract(
    api_paths: tuple[Path, Path],
) -> None:
    schema = create_app(make_settings(*api_paths)).openapi()
    assert OPENAPI_PATH.exists(), "run: python -m app.export_openapi"
    assert OPENAPI_PATH.read_text(encoding="utf-8") == render(schema), (
        "docs/openapi.json is stale; run: python -m app.export_openapi"
    )
    expected = {
        ("get", "/health"),
        ("post", "/api/v1/auth/login"),
        ("get", "/api/v1/auth/me"),
        ("get", "/api/v1/branches"),
        ("get", "/api/v1/branches/{branch_id}/inventory"),
        ("post", "/api/v1/stock-counts/batch"),
        ("get", "/api/v1/forecasts/recommendations"),
        ("post", "/api/v1/purchase-orders"),
        ("get", "/api/v1/purchase-orders"),
        ("get", "/api/v1/purchase-orders/{po_id}"),
        ("post", "/api/v1/purchase-orders/{po_id}/decision"),
        ("get", "/api/v1/analytics/kpis"),
    }
    served = {(method, path) for path, ops in schema["paths"].items() for method in ops}
    assert served == expected
    assert "bearer" in json.dumps(schema["components"]["securitySchemes"]).lower()
