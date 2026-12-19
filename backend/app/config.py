"""Runtime settings, read from environment variables (and an optional ``backend/.env``)."""

from __future__ import annotations

from functools import lru_cache
from pathlib import Path

from pydantic import Field, ValidationInfo, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

from data.paths import BACKEND_DIR, default_artifacts_dir, default_db_path

API_VERSION = "1.0.0"
# Used only when JWT_SECRET_KEY is unset; the app logs a loud warning at startup.
DEV_JWT_SECRET = "dev-only-insecure-parline-secret-change-me-0000"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=BACKEND_DIR / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
        populate_by_name=True,
    )

    db_path: Path = Field(default_factory=default_db_path, alias="PARLINE_DB_PATH")
    artifacts_dir: Path = Field(
        default_factory=default_artifacts_dir, alias="PARLINE_ARTIFACTS_DIR"
    )
    jwt_secret_key: str = Field(default="", alias="JWT_SECRET_KEY")
    jwt_expires_minutes: int = Field(default=480, ge=5, le=24 * 60, alias="JWT_EXPIRES_MINUTES")
    cors_origins: str = Field(
        default="http://localhost:8501,http://localhost:3000", alias="CORS_ORIGINS"
    )
    log_level: str = Field(default="INFO", alias="LOG_LEVEL")
    db_lock_timeout_seconds: float = Field(default=5.0, gt=0, alias="DB_LOCK_TIMEOUT_SECONDS")

    @field_validator("db_path", "artifacts_dir", mode="before")
    @classmethod
    def _default_when_blank(cls, value: object, info: ValidationInfo) -> object:
        if isinstance(value, str) and not value.strip():
            return default_db_path() if info.field_name == "db_path" else default_artifacts_dir()
        return Path(value).expanduser() if isinstance(value, str) else value

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]

    @property
    def uses_dev_secret(self) -> bool:
        return not self.jwt_secret_key.strip()

    @property
    def effective_jwt_secret(self) -> str:
        return DEV_JWT_SECRET if self.uses_dev_secret else self.jwt_secret_key


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    return Settings()
