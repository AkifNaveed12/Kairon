"""Production settings must reject dev OAuth callbacks (Phase 3 config hardening)."""

import pytest
from pydantic import ValidationError

from app.core.config import Settings

BASE = {
    "_env_file": None,
    "supabase_url": "https://example.supabase.co",
    "SUPABASE_SERVICE_ROLE_KEY": "service-key",
    "DATABASE_URL": "postgresql://u:p@db.example.com:6543/postgres",
    "token_encryption_key": "k",
    "oauth_state_signing_key": "s",
}


def make(**overrides: str) -> Settings:
    return Settings(**{**BASE, **overrides})  # type: ignore[arg-type]


def test_development_allows_localhost_callback() -> None:
    s = make(app_env="development", google_oauth_redirect_uri="http://localhost:8000/api/v1/x/callback")
    assert s.google_oauth_redirect_uri.startswith("http://localhost")


def test_production_accepts_https_and_unset_callbacks() -> None:
    s = make(app_env="production", google_oauth_redirect_uri="https://api.example.com/api/v1/x/callback")
    assert s.notion_oauth_redirect_uri == ""


@pytest.mark.parametrize("url", ["http://api.example.com/cb", "https://localhost:8000/cb", "http://127.0.0.1:8000/cb"])
def test_production_rejects_dev_callbacks(url: str) -> None:
    with pytest.raises(ValidationError, match="NOTION_OAUTH_REDIRECT_URI"):
        make(app_env="production", notion_oauth_redirect_uri=url)
