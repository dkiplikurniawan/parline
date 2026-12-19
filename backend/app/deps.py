"""Shared FastAPI dependencies (application state, language, request id)."""

from __future__ import annotations

from typing import Annotated

from fastapi import Depends, Request

from app.artifacts import ArtifactStore
from app.db import Database
from app.errors import request_id_of
from app.i18n import negotiate
from app.schemas import ErrorResponse
from app.services.forecast_service import ForecastStore


def get_db(request: Request) -> Database:
    return request.app.state.db


def get_store(request: Request) -> ForecastStore:
    return request.app.state.store


def get_artifacts(request: Request) -> ArtifactStore:
    return request.app.state.artifacts


def get_language(request: Request) -> str:
    return negotiate(request.headers.get("accept-language"))


def get_request_id(request: Request) -> str:
    return request_id_of(request)


DbDep = Annotated[Database, Depends(get_db)]
StoreDep = Annotated[ForecastStore, Depends(get_store)]
ArtifactsDep = Annotated[ArtifactStore, Depends(get_artifacts)]
LanguageDep = Annotated[str, Depends(get_language)]
RequestIdDep = Annotated[str, Depends(get_request_id)]


def error_responses(*codes: int) -> dict[int | str, dict]:
    """OpenAPI documentation for the shared error envelope (API_CONTRACT §1.1)."""
    descriptions = {
        401: "UNAUTHORIZED or INVALID_CREDENTIALS",
        403: "FORBIDDEN_ROLE or BRANCH_ACCESS_DENIED",
        404: "NOT_FOUND",
        409: "PO_NOT_DRAFT or DRAFT_ALREADY_EXISTS",
        422: "VALIDATION_ERROR or a business-rule error code",
        503: "SERVICE_UNAVAILABLE or FORECASTS_UNAVAILABLE",
    }
    return {code: {"model": ErrorResponse, "description": descriptions[code]} for code in codes}
