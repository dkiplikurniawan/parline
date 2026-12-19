"""POST /api/v1/auth/login and GET /api/v1/auth/me (API_CONTRACT §3.2)."""

from __future__ import annotations

from typing import Any

from fastapi import APIRouter, Request

from app.auth import CurrentUserDep, authenticate, issue_token
from app.deps import DbDep, error_responses
from app.schemas import LoginRequest, LoginResponse, UserOut

router = APIRouter(prefix="/api/v1/auth", tags=["auth"])


@router.post(
    "/login",
    response_model=LoginResponse,
    summary="Exchange demo credentials for a JWT",
    responses=error_responses(401, 422),
)
def login(body: LoginRequest, request: Request, db: DbDep) -> dict[str, Any]:
    user = authenticate(db, body.username, body.password)
    token, expires_in = issue_token(user, request.app.state.settings)
    return {
        "access_token": token,
        "token_type": "bearer",
        "expires_in": expires_in,
        "user": user.public(),
    }


@router.get(
    "/me",
    response_model=UserOut,
    summary="The account behind the bearer token (used to restore a session)",
    responses=error_responses(401),
)
def me(user: CurrentUserDep) -> dict[str, Any]:
    return user.public()
