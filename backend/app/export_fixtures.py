"""Record the Flutter app's demo/offline mock fixtures from the real API.

    python -m app.export_fixtures            # writes mobile/assets/fixtures/
                                             # and mobile/test/fixtures/decision_parity.json

The API runs in-process against a **temporary copy** of the simulated database (the demo
database is never modified), with the clock frozen at the business date so the files are
reproducible. Every response is stored exactly as the API returned it, except that the JWTs
are replaced with inert placeholders. ``index.json`` maps each file to its endpoint and
response schema. The backend test suite validates every fixture against the API's response
models, and the Flutter contract test parses every fixture through the app's DTOs.

``decision_inputs_<branch>.json`` is the one non-API fixture: the stock-independent inputs the
mock backend needs to recompute recommendations after counts and orders (``app.mock_inputs``).
``decision_parity.json`` (test-only, not bundled with the app) holds Python's answers for
several stock states; the Flutter engine must reproduce them.
"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
import tempfile
from collections.abc import Iterator
from contextlib import contextmanager
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any
from unittest import mock

from fastapi.testclient import TestClient

from app.config import Settings
from app.main import create_app
from app.mock_inputs import PARITY_COLUMNS, decision_inputs, parity_cases
from data.data_pipeline import resolve_demo_password
from data.paths import BACKEND_DIR, default_artifacts_dir, default_db_path, load_local_env

FIXTURES_DIR = BACKEND_DIR.parent / "mobile" / "assets" / "fixtures"
PARITY_FILE = BACKEND_DIR.parent / "mobile" / "test" / "fixtures" / "decision_parity.json"
BRANCHES = ("BR01", "BR02", "BR03", "BR04", "BR05")
LANGUAGES = ("en", "id")
FROZEN_START = datetime(2026, 12, 1, 0, 30, 0)  # 07:30 Asia/Jakarta on the business date
MOCK_TOKENS = {"staff.central": "demo-mock-token-staff", "manager.area1": "demo-mock-token-manager"}


@contextmanager
def frozen_clock() -> Iterator[None]:
    """Each write gets the next minute after 2026-12-01T00:30Z, so timestamps are stable."""
    ticks = iter(FROZEN_START + timedelta(minutes=i) for i in range(10_000))

    def now() -> datetime:
        return next(ticks)

    with (
        mock.patch("app.services.stock_service.utc_now_naive", now),
        mock.patch("app.services.po_service.utc_now_naive", now),
    ):
        yield


class Recorder:
    def __init__(self, client: TestClient, output: Path) -> None:
        self.client = client
        self.output = output
        self.index: list[dict[str, Any]] = []

    def save(
        self,
        name: str,
        endpoint: str,
        schema: str,
        payload: Any,
        *,
        status: int = 200,
        compact: bool = False,
        **meta: Any,
    ) -> None:
        text = (
            json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
            if compact
            else json.dumps(payload, ensure_ascii=False, indent=2)
        )
        (self.output / name).write_text(text + "\n", encoding="utf-8")
        self.index.append(
            {"file": name, "endpoint": endpoint, "status": status, "schema": schema, **meta}
        )

    def call(
        self, method: str, path: str, headers: dict[str, str], expect: int = 200, **kwargs: Any
    ) -> Any:
        response = self.client.request(method, path, headers=headers, **kwargs)
        if response.status_code != expect:
            raise RuntimeError(f"{method} {path} -> {response.status_code}: {response.text}")
        return response.json()


def record(client: TestClient, output: Path, password: str) -> list[dict[str, Any]]:
    rec = Recorder(client, output)
    tokens: dict[str, dict[str, str]] = {}
    for username, placeholder in MOCK_TOKENS.items():
        body = rec.call(
            "POST", "/api/v1/auth/login", {}, json={"username": username, "password": password}
        )
        tokens[username] = {"Authorization": f"Bearer {body['access_token']}"}
        body["access_token"] = placeholder
        role = body["user"]["role"]
        rec.save(
            f"login_{role}.json",
            "POST /api/v1/auth/login",
            "LoginResponse",
            body,
            username=username,
        )
    manager = tokens["manager.area1"]

    rec.save("health.json", "GET /health", "HealthResponse", rec.call("GET", "/health", {}))
    rec.save(
        "branches.json",
        "GET /api/v1/branches",
        "BranchListResponse",
        rec.call("GET", "/api/v1/branches", manager),
    )
    for branch in BRANCHES:
        page = rec.call(
            "GET", f"/api/v1/branches/{branch}/inventory", manager, params={"page_size": 100}
        )
        rec.save(
            f"inventory_{branch}.json",
            "GET /api/v1/branches/{branch_id}/inventory",
            "InventoryPage",
            page,
            branch_id=branch,
            compact=True,
        )
        for language in LANGUAGES:
            body = rec.call(
                "GET",
                "/api/v1/forecasts/recommendations",
                {**manager, "Accept-Language": language},
                params={"branch_id": branch, "include_daily": True, "include_history": True},
            )
            rec.save(
                f"recommendations_{branch}_{language}.json",
                "GET /api/v1/forecasts/recommendations",
                "RecommendationsResponse",
                body,
                branch_id=branch,
                language=language,
                compact=True,
            )
    rec.save(
        "kpis_all.json",
        "GET /api/v1/analytics/kpis",
        "KpiResponse",
        rec.call("GET", "/api/v1/analytics/kpis", manager),
    )
    for branch in BRANCHES:
        rec.save(
            f"kpis_{branch}.json",
            "GET /api/v1/analytics/kpis",
            "KpiResponse",
            rec.call("GET", "/api/v1/analytics/kpis", manager, params={"branch_id": branch}),
            branch_id=branch,
        )

    # Purchase orders: one open draft (BR01) and one rejected order (BR05).
    draft = rec.call(
        "POST", "/api/v1/purchase-orders", manager, expect=201, json={"branch_id": "BR01"}
    )
    rejected = rec.call(
        "POST", "/api/v1/purchase-orders", manager, expect=201, json={"branch_id": "BR05"}
    )
    rec.call(
        "POST",
        f"/api/v1/purchase-orders/{rejected['po_id']}/decision",
        manager,
        json={
            "decision": "reject",
            "override_reason": "Supplier closed for stock-taking this week",
        },
    )
    for po_id in (draft["po_id"], rejected["po_id"]):
        for language in LANGUAGES:
            rec.save(
                f"purchase_order_{po_id}_{language}.json",
                "GET /api/v1/purchase-orders/{po_id}",
                "PurchaseOrderDetail",
                rec.call(
                    "GET",
                    f"/api/v1/purchase-orders/{po_id}",
                    {**manager, "Accept-Language": language},
                ),
                po_id=po_id,
                language=language,
                compact=True,
            )
    rec.save(
        "purchase_orders.json",
        "GET /api/v1/purchase-orders",
        "PurchaseOrderPage",
        rec.call("GET", "/api/v1/purchase-orders", manager),
    )
    rec.save(
        "error_po_not_draft.json",
        "POST /api/v1/purchase-orders/{po_id}/decision",
        "ErrorResponse",
        rec.call(
            "POST",
            f"/api/v1/purchase-orders/{rejected['po_id']}/decision",
            {**manager, "X-Request-ID": "fixture-request-0001"},
            expect=409,
            json={"decision": "approve"},
        ),
        status=409,
    )
    return rec.index


def record_decision_inputs(client: TestClient, output: Path, parity_file: Path) -> list[Any]:
    """Mock-only inputs per branch (listed in the index) plus the test-only parity file."""
    entries = []
    parity = []
    with client.app.state.db.read() as con:
        store = client.app.state.store
        for branch in BRANCHES:
            name = f"decision_inputs_{branch}.json"
            payload = decision_inputs(con, store, branch)
            (output / name).write_text(
                json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n",
                encoding="utf-8",
            )
            entries.append(
                {
                    "file": name,
                    "endpoint": None,
                    "status": None,
                    "schema": "MockDecisionInputs",
                    "branch_id": branch,
                }
            )
            # Message texts once (BR01 covers every decision message); codes and params for all.
            parity.append(parity_cases(con, store, branch, with_messages=branch == "BR01"))
    parity_file.parent.mkdir(parents=True, exist_ok=True)
    document = {
        "description": "Expected outputs of data/reorder.py for several stock states, written "
        "by backend/app/export_fixtures.py. The Flutter reorder engine must reproduce them. "
        "SIMULATED data for a fictional retail chain.",
        "is_simulated": True,
        "columns": list(PARITY_COLUMNS),
        "branches": parity,
    }
    parity_file.write_text(
        json.dumps(document, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8"
    )
    return entries


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--db", type=Path, default=None)
    parser.add_argument("--artifacts-dir", type=Path, default=None)
    parser.add_argument("--output", type=Path, default=FIXTURES_DIR)
    parser.add_argument("--parity-output", type=Path, default=PARITY_FILE)
    load_local_env()
    args = parser.parse_args(argv)
    source = args.db or default_db_path()
    if not source.exists():
        print(f"ERROR: {source} not found; run python -m data.data_pipeline", file=sys.stderr)
        return 2
    args.output.mkdir(parents=True, exist_ok=True)
    for old in args.output.glob("*.json"):
        old.unlink()
    with tempfile.TemporaryDirectory() as work:
        copy = Path(work) / "fixtures.duckdb"
        shutil.copy(source, copy)
        settings = Settings(
            PARLINE_DB_PATH=str(copy),
            PARLINE_ARTIFACTS_DIR=str(args.artifacts_dir or default_artifacts_dir()),
            JWT_SECRET_KEY="fixture-export-only-secret-not-used-elsewhere",
        )
        with frozen_clock(), TestClient(create_app(settings)) as client:
            index = record(client, args.output, resolve_demo_password())
            index += record_decision_inputs(client, args.output, args.parity_output)
    manifest = {
        "description": "Demo/offline mock fixtures recorded from the ParLine API by "
        "backend/app/export_fixtures.py. SIMULATED data for a fictional retail chain; "
        "tokens are inert placeholders; timestamps are frozen at the business date.",
        "is_simulated": True,
        "files": index,
    }
    (args.output / "index.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    total = sum(p.stat().st_size for p in args.output.glob("*.json"))
    print(f"Wrote {len(index)} fixtures ({total / 1024:.0f} KiB) to {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
