from functools import lru_cache
from pathlib import Path
from typing import Literal
from urllib.parse import quote, unquote, urlsplit

from pydantic import AliasChoices, Field, ValidationError, field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

ENV_FILE = Path(__file__).resolve().parents[2] / ".env"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=ENV_FILE, env_file_encoding="utf-8", extra="ignore")

    app_env: Literal["development", "test", "staging", "production"] = "development"
    supabase_url: str = Field(min_length=1)
    # Supabase now calls the service-role key the "secret key"; accept either name.
    supabase_service_role_key: str = Field(
        min_length=1, repr=False, validation_alias=AliasChoices("SUPABASE_SERVICE_ROLE_KEY", "SUPABASE_SECRET_KEY")
    )
    database_url: str = Field(
        min_length=1, repr=False, validation_alias=AliasChoices("DATABASE_URL", "SUPABASE_DB_URL", "POSTGRES_URL")
    )
    token_encryption_key: str = Field(min_length=1, repr=False)
    oauth_state_signing_key: str = Field(min_length=1, repr=False)
    gemini_api_key: str = Field(default="", repr=False)
    groq_api_key: str = Field(default="", repr=False)

    # Defaults — override through env only when an environment needs it.
    log_level: str = "INFO"
    cors_origins: list[str] = []
    db_pool_size: int = 5
    db_max_overflow: int = 5
    rate_limit_window_seconds: int = 60
    rate_limits: dict[str, int] = {"reads": 120, "writes": 60, "auth": 10, "internal": 30}
    # uvicorn reads WEB_CONCURRENCY as its worker count; limits are split across workers (see rate_limit.py).
    web_concurrency: int = 1
    ai_stt_model: str = "whisper-large-v3-turbo"
    ai_fast_model: str = "openai/gpt-oss-120b"
    ai_gemini_model: str = "gemini-3.5-flash"
    ai_timeout_seconds: float = 20.0
    # Vision reads a whole timetable/syllabus; successful calls measured 17-50 s. A timed-out model is not retried:
    # the router moves on to the next model, and the whole chain stops after `ai_vision_budget_seconds`.
    ai_vision_timeout_seconds: float = 60.0
    ai_vision_budget_seconds: float = 150.0
    # Measured on a real grid timetable: gemini-3.6-flash read every class correctly in ~21 s; flash-lite answers in
    # ~5 s as a last resort. ("gemini-flash-latest" took 80-180 s and misread spans, so it is no longer a fallback.)
    ai_gemini_vision_fallback_models: list[str] = ["gemini-3.6-flash", "gemini-3.1-flash-lite"]
    ai_max_retries: int = 2
    ai_daily_requests_per_user: int = 40
    ai_max_audio_bytes: int = 10 * 1024 * 1024
    ai_max_audio_seconds: int = 120
    upload_max_bytes: int = 10 * 1024 * 1024
    signed_url_expires_seconds: int = 60
    storage_bucket_uploads: str = "user-uploads"
    google_oauth_client_id: str = ""
    google_oauth_client_secret: str = Field(default="", repr=False)
    google_oauth_redirect_uri: str = ""
    # Phase 16 GitHub OAuth app (optional; connect returns 503 INTEGRATION_NOT_CONFIGURED when unset).
    github_oauth_client_id: str = ""
    github_oauth_client_secret: str = Field(default="", repr=False)
    github_oauth_redirect_uri: str = ""
    # Phase 18 Notion public integration (optional; connect returns 503 when unset).
    notion_oauth_client_id: str = ""
    notion_oauth_client_secret: str = Field(default="", repr=False)
    notion_oauth_redirect_uri: str = ""
    # Phase 19 YouTube Data API v3 key (server-side only; search/metadata return 503 when unset).
    youtube_api_key: str = Field(default="", repr=False)
    # Shared Notion internal-integration token: a demo workspace any user can connect to without OAuth.
    notion_api_token: str = Field(default="", repr=False)
    # Phase 17 n8n → /internal/* bearer token; unset disables those routes (404).
    internal_api_token: str = Field(default="", repr=False)
    # Phase 25 optional Sentry crash & error tracking DSN (never exposed to clients).
    sentry_dsn: str = Field(default="", repr=False)
    # Phase 26 worker pool scaling, leases, backpressure, and provider concurrency caps.
    job_lease_seconds: int = 120
    job_heartbeat_interval_seconds: float = 30.0
    job_max_queued_per_pool: int = 500
    job_pool_concurrency: dict[str, int] = {
        "default": 4,
        "ai": 2,
        "imports": 2,
        "sync": 3,
        "notifications": 4,
    }
    provider_concurrency_limits: dict[str, int] = {
        "gemini": 2,
        "groq": 3,
        "google_calendar": 3,
        "github": 3,
        "notion": 2,
    }

    @field_validator("database_url")
    @classmethod
    def _encode_password(cls, url: str) -> str:
        """Percent-encode the password so dashboard-copied URLs with @ : / # in it still parse."""
        scheme, sep, rest = url.partition("://")
        creds, at, host = rest.rpartition("@")
        if not (sep and at and ":" in creds):
            return url
        user, _, password = creds.partition(":")
        return f"{scheme}://{user}:{quote(unquote(password), safe='')}@{host}"

    @model_validator(mode="after")
    def _production_urls(self) -> "Settings":
        """Production must not carry dev callbacks: a localhost/http redirect breaks OAuth on every phone."""
        if self.app_env != "production":
            return self
        bad: list[str] = []
        for name in ("google_oauth_redirect_uri", "github_oauth_redirect_uri", "notion_oauth_redirect_uri"):
            url = getattr(self, name)
            host = urlsplit(url).hostname or ""
            if url and (not url.startswith("https://") or host in {"localhost", "127.0.0.1", "10.0.2.2"}):
                bad.append(name.upper())
        if bad:
            raise ValueError(f"production requires public https:// values for {', '.join(bad)}")
        return self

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
        names = sorted({str(err["loc"][0]).upper() for err in e.errors() if err["loc"]})
        # Model-level checks have no field location; their messages name variables, never values.
        notes = [str(err["msg"]) for err in e.errors() if not err["loc"]]
        detail = "; ".join(([f"Missing or invalid environment variables: {', '.join(names)}"] if names else []) + notes)
        raise RuntimeError(detail) from None
