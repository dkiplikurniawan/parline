"""ParLine API: FastAPI application factory.

Run locally from ``backend/``::

    uvicorn app.main:app --reload --port 8000

Every value the API serves comes from deterministic SIMULATED data for a fictional chain.
"""

from __future__ import annotations

import logging
import re
import uuid
from typing import Any

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from starlette.datastructures import MutableHeaders
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from app.artifacts import ArtifactStore
from app.config import API_VERSION, Settings, get_settings
from app.db import Database, DatabaseUnavailableError
from app.errors import install_error_handlers
from app.routers import analytics, auth, branches, forecasts, purchase_orders, stock_counts
from app.schemas import HealthResponse
from app.services.forecast_service import ForecastStore, business_dates

LOG = logging.getLogger("parline.api")
_REQUEST_ID = re.compile(r"[A-Za-z0-9._:-]{1,128}")

DESCRIPTION = """\
Offline-first inventory and calibrated restock API for **ParLine**, a portfolio
project. **All data is deterministic simulated data for a fictional retail chain**; no
endpoint serves real stores, customers or revenue. Demo accounts are flagged `is_demo`.
"""


class RequestIdMiddleware:
    """Accepts a safe ``X-Request-ID`` or generates one, stores it on ``request.state``
    and echoes it on every response (API_CONTRACT §1)."""

    def __init__(self, app: ASGIApp) -> None:
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        incoming = ""
        for name, value in scope.get("headers", []):
            if name == b"x-request-id":
                incoming = value.decode("latin-1").strip()
                break
        request_id = incoming if _REQUEST_ID.fullmatch(incoming) else str(uuid.uuid4())
        scope.setdefault("state", {})["request_id"] = request_id

        async def send_with_id(message: Message) -> None:
            if message["type"] == "http.response.start":
                headers = MutableHeaders(scope=message)
                if "x-request-id" not in headers:
                    headers.append("X-Request-ID", request_id)
            await send(message)

        await self.app(scope, receive, send_with_id)


def _configure_logging(level: str) -> None:
    logging.basicConfig(
        level=level.upper(), format="%(asctime)s %(levelname)s %(name)s: %(message)s"
    )
    logging.getLogger("parline").setLevel(level.upper())


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()
    _configure_logging(settings.log_level)
    if settings.uses_dev_secret:
        LOG.warning(
            "JWT_SECRET_KEY is not set: tokens are signed with a public development secret. "
            "Set JWT_SECRET_KEY (see backend/.env.example) before exposing this API."
        )

    app = FastAPI(
        title="ParLine API",
        version=API_VERSION,
        description=DESCRIPTION,
        openapi_tags=[
            {"name": "health", "description": "Liveness and readiness."},
            {"name": "auth", "description": "Demo-account login (JWT, HS256)."},
            {"name": "branches", "description": "Exception overview and inventory."},
            {"name": "stock-counts", "description": "Idempotent offline stock-count sync."},
            {"name": "forecasts", "description": "Calibrated recommendations."},
            {"name": "purchase-orders", "description": "Draft, review, decide."},
            {"name": "analytics", "description": "KPIs and backtest accuracy."},
        ],
    )
    app.state.settings = settings
    app.state.db = Database(settings.db_path, lock_timeout=settings.db_lock_timeout_seconds)
    app.state.store = ForecastStore()
    app.state.artifacts = ArtifactStore(settings.artifacts_dir)

    install_error_handlers(app)
    app.add_middleware(RequestIdMiddleware)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origin_list,
        allow_methods=["GET", "POST", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "Accept-Language", "X-Request-ID"],
        expose_headers=["X-Request-ID"],
    )

    @app.get(
        "/health",
        response_model=HealthResponse,
        tags=["health"],
        summary="Liveness and readiness (unauthenticated)",
        responses={503: {"model": HealthResponse, "description": "Database unavailable"}},
    )
    def health(request: Request) -> Any:
        db: Database = request.app.state.db
        store: ForecastStore = request.app.state.store
        artifacts: ArtifactStore = request.app.state.artifacts
        try:
            with db.read() as con:
                row = con.execute(
                    "SELECT is_simulated, dataset_id, business_as_of_date FROM data_provenance"
                ).fetchone()
                run = store.production_run(con)
                _, as_of = business_dates(con)
        except DatabaseUnavailableError as exc:
            LOG.error("Health check: database unavailable: %s", exc)
            body = {"status": "unavailable", "version": API_VERSION, "database": "unavailable"}
            return JSONResponse(status_code=503, content=body)
        production_ready = run is not None and run.as_of == as_of
        metrics_ready = artifacts.metrics() is not None
        return {
            "status": "ok" if production_ready and metrics_ready else "degraded",
            "version": API_VERSION,
            "database": "ok",
            "artifacts": {"metrics_json": metrics_ready, "production_forecast": production_ready},
            "data": {
                "is_simulated": bool(row[0]),
                "dataset_id": row[1],
                "business_as_of_date": row[2],
            },
        }

    for module in (auth, branches, stock_counts, forecasts, purchase_orders, analytics):
        app.include_router(module.router)
    return app


app = create_app()
