"""The single error envelope of API_CONTRACT §1.1 and the handlers that produce it."""

from __future__ import annotations

import logging
from typing import Any

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.db import DatabaseUnavailableError
from app.i18n import message, negotiate

LOG = logging.getLogger("parline.api")


class ApiError(Exception):
    """A business error with a stable ``code`` (see API_CONTRACT §1.1)."""

    def __init__(self, status: int, code: str, details: list[dict[str, Any]] | None = None) -> None:
        super().__init__(code)
        self.status = status
        self.code = code
        self.details = details or []


def request_id_of(request: Request) -> str:
    return getattr(request.state, "request_id", "")


def error_response(
    request: Request, status: int, code: str, details: list[dict[str, Any]] | None = None
) -> JSONResponse:
    language = negotiate(request.headers.get("accept-language"))
    body = {
        "error": {
            "code": code,
            "message": message(code, language),
            "details": details or [],
            "request_id": request_id_of(request),
        }
    }
    headers = {"X-Request-ID": request_id_of(request)}
    if status == 401:
        headers["WWW-Authenticate"] = "Bearer"
    return JSONResponse(status_code=status, content=body, headers=headers)


def _validation_details(exc: RequestValidationError) -> list[dict[str, Any]]:
    details = []
    for error in exc.errors():
        location = [str(part) for part in error.get("loc", ()) if part not in ("body", "query")]
        details.append({"field": ".".join(location) or "request", "issue": error.get("msg", "")})
    return details


def install_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(ApiError)
    async def _api_error(request: Request, exc: ApiError) -> JSONResponse:
        return error_response(request, exc.status, exc.code, exc.details)

    @app.exception_handler(RequestValidationError)
    async def _validation(request: Request, exc: RequestValidationError) -> JSONResponse:
        return error_response(request, 422, "VALIDATION_ERROR", _validation_details(exc))

    @app.exception_handler(StarletteHTTPException)
    async def _http(request: Request, exc: StarletteHTTPException) -> JSONResponse:
        if exc.status_code == 404:
            return error_response(request, 404, "NOT_FOUND")
        if exc.status_code == 405:
            return error_response(
                request, 405, "VALIDATION_ERROR", [{"field": "method", "issue": "not allowed"}]
            )
        LOG.warning(
            "HTTP %s on %s (request_id=%s)",
            exc.status_code,
            request.url.path,
            request_id_of(request),
        )
        return error_response(request, exc.status_code, "VALIDATION_ERROR")

    @app.exception_handler(DatabaseUnavailableError)
    async def _database(request: Request, exc: DatabaseUnavailableError) -> JSONResponse:
        LOG.error("Database unavailable (request_id=%s): %s", request_id_of(request), exc)
        return error_response(request, 503, "SERVICE_UNAVAILABLE")

    @app.exception_handler(Exception)
    async def _unexpected(request: Request, exc: Exception) -> JSONResponse:
        LOG.exception("Unhandled error (request_id=%s)", request_id_of(request))
        return error_response(request, 500, "INTERNAL_ERROR")
