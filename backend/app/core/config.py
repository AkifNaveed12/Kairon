from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import Field, ValidationError
from pydantic_settings import BaseSettings, SettingsConfigDict

ENV_FILE = Path(__file__).resolve().parents[2] / ".env"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=ENV_FILE, env_file_encoding="utf-8", extra="ignore")

    app_env: Literal["development", "test", "staging", "production"]
    supabase_url: str = Field(min_length=1)
    supabase_service_role_key: str = Field(min_length=1, repr=False)
    database_url: str = Field(min_length=1, repr=False)
    token_encryption_key: str = Field(min_length=1, repr=False)
    oauth_state_signing_key: str = Field(min_length=1, repr=False)

    # Defaults — override through env only when an environment needs it.
    log_level: str = "INFO"
    cors_origins: list[str] = []
    db_pool_size: int = 5
    db_max_overflow: int = 5
    rate_limit_window_seconds: int = 60
    rate_limits: dict[str, int] = {"reads": 120, "writes": 60, "auth": 10}

    @property
    def supabase_base(self) -> str:
        return self.supabase_url.rstrip("/")

    @property
    def async_database_url(self) -> str:
        url = self.database_url
        for prefix in ("postgresql://", "postgres://"):
            if url.startswith(prefix):
                return "postgresql+asyncpg://" + url[len(prefix) :]
        return url


@lru_cache
def get_settings() -> Settings:
    try:
        return Settings()
    except ValidationError as e:
        # Report variable names only — never values.
        names = sorted({str(err["loc"][0]).upper() for err in e.errors()})
        raise RuntimeError(f"Missing or invalid environment variables: {', '.join(names)}") from None
