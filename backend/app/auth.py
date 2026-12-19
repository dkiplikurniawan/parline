"""JWT authentication (PyJWT, HS256) and role / branch access checks."""

from __future__ import annotations

from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
from typing import Annotated, Any

import jwt
from fastapi import Depends, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.config import Settings
from app.db import Database
from app.errors import ApiError
from data.passwords import hash_password, verify_password

ALGORITHM = "HS256"
_bearer = HTTPBearer(auto_error=False, description="JWT from POST /api/v1/auth/login")
# Verified against for unknown usernames so both failure paths cost the same scrypt time.
_TIMING_DUMMY_HASH = hash_password("parline-timing-equaliser", salt=b"\x00" * 16)


@dataclass(frozen=True)
class CurrentUser:
    user_id: int
    username: str
    display_name: str
    role: str  # "branch_staff" | "area_manager"
    branch_id: str | None
    area_code: str
    is_demo: bool

    @property
    def is_manager(self) -> bool:
        return self.role == "area_manager"

    def public(self) -> dict[str, Any]:
        return {
            "user_id": self.user_id,
            "username": self.username,
            "display_name": self.display_name,
            "role": self.role,
            "branch_id": self.branch_id,
            "area_code": self.area_code,
            "is_demo": self.is_demo,
        }


_USER_COLUMNS = "user_id, username, display_name, role, branch_id, area_code, is_demo"


def _user_from_row(row: tuple) -> CurrentUser:
    return CurrentUser(
        user_id=int(row[0]),
        username=row[1],
        display_name=row[2],
        role=row[3],
        branch_id=row[4],
        area_code=row[5],
        is_demo=bool(row[6]),
    )


def authenticate(db: Database, username: str, password: str) -> CurrentUser:
    with db.read() as con:
        row = con.execute(
            f"SELECT {_USER_COLUMNS}, password_hash FROM users WHERE username = ? AND is_active",
            [username.strip()],
        ).fetchone()
    if row is None:
        verify_password(password, _TIMING_DUMMY_HASH)
        raise ApiError(401, "INVALID_CREDENTIALS")
    if not verify_password(password, row[7]):
        raise ApiError(401, "INVALID_CREDENTIALS")
    return _user_from_row(row)


def issue_token(user: CurrentUser, settings: Settings) -> tuple[str, int]:
    now = datetime.now(UTC)
    lifetime = timedelta(minutes=settings.jwt_expires_minutes)
    claims = {
        "sub": str(user.user_id),
        "username": user.username,
        "role": user.role,
        "branch_id": user.branch_id,
        "area_code": user.area_code,
        "is_demo": user.is_demo,
        "iat": int(now.timestamp()),
        "exp": int((now + lifetime).timestamp()),
    }
    token = jwt.encode(claims, settings.effective_jwt_secret, algorithm=ALGORITHM)
    return token, int(lifetime.total_seconds())


def decode_token(token: str, settings: Settings) -> dict[str, Any]:
    try:
        return jwt.decode(
            token,
            settings.effective_jwt_secret,
            algorithms=[ALGORITHM],
            options={"require": ["sub", "exp", "iat", "role"]},
        )
    except jwt.PyJWTError as exc:
        raise ApiError(401, "UNAUTHORIZED") from exc


def current_user(
    request: Request,
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
) -> CurrentUser:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise ApiError(401, "UNAUTHORIZED")
    settings: Settings = request.app.state.settings
    claims = decode_token(credentials.credentials, settings)
    try:
        user_id = int(claims["sub"])
    except (TypeError, ValueError) as exc:
        raise ApiError(401, "UNAUTHORIZED") from exc
    db: Database = request.app.state.db
    with db.read() as con:
        row = con.execute(
            f"SELECT {_USER_COLUMNS} FROM users WHERE user_id = ? AND is_active", [user_id]
        ).fetchone()
    if row is None:  # deactivated or deleted since the token was issued
        raise ApiError(401, "UNAUTHORIZED")
    return _user_from_row(row)


CurrentUserDep = Annotated[CurrentUser, Depends(current_user)]


def require_manager(user: CurrentUserDep) -> CurrentUser:
    if not user.is_manager:
        raise ApiError(403, "FORBIDDEN_ROLE")
    return user


ManagerDep = Annotated[CurrentUser, Depends(require_manager)]


def visible_branches(db: Database, user: CurrentUser) -> list[str]:
    """Branches the user may read: their own (staff) or every active branch in the area."""
    if not user.is_manager:
        return [user.branch_id] if user.branch_id else []
    with db.read() as con:
        rows = con.execute(
            "SELECT branch_id FROM branches WHERE area_code = ? AND is_active ORDER BY branch_id",
            [user.area_code],
        ).fetchall()
    return [r[0] for r in rows]


def ensure_branch_access(db: Database, user: CurrentUser, branch_id: str) -> None:
    """404 for an unknown branch, 403 for a branch outside the user's scope."""
    with db.read() as con:
        exists = con.execute(
            "SELECT 1 FROM branches WHERE branch_id = ? AND is_active", [branch_id]
        ).fetchone()
    if exists is None:
        raise ApiError(404, "NOT_FOUND", [{"field": "branch_id", "issue": "unknown branch"}])
    if branch_id not in visible_branches(db, user):
        raise ApiError(403, "BRANCH_ACCESS_DENIED")
