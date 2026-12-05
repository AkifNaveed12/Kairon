"""Phase 17: /internal/* accepts only the server-side bearer token and is invisible when no token is configured."""

from types import SimpleNamespace
from typing import Any

import pytest
from pydantic import ValidationError

from app.core.config import get_settings
from app.core.errors import AppError
from app.modules.automation.router import TriggerIn, internal_caller

_REQ: Any = SimpleNamespace(client=SimpleNamespace(host="10.0.0.9"))


async def test_disabled_without_token(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(get_settings(), "internal_api_token", "")
    with pytest.raises(AppError) as err:
        await internal_caller(_REQ, "Bearer anything")
    assert err.value.status == 404


@pytest.mark.parametrize("header", [None, "Bearer wrong", "Basic s3cret-token", "s3cret-token"])
async def test_rejects_bad_tokens(monkeypatch: pytest.MonkeyPatch, header: str | None) -> None:
    monkeypatch.setattr(get_settings(), "internal_api_token", "s3cret-token")
    with pytest.raises(AppError) as err:
        await internal_caller(_REQ, header)
    assert err.value.status == 401


async def test_accepts_token_then_rate_limits(monkeypatch: pytest.MonkeyPatch) -> None:
    settings = get_settings()
    monkeypatch.setattr(settings, "internal_api_token", "s3cret-token")
    monkeypatch.setattr(settings, "rate_limits", {**settings.rate_limits, "internal": 2})
    req: Any = SimpleNamespace(client=SimpleNamespace(host="10.9.9.9"))
    await internal_caller(req, "Bearer s3cret-token")
    await internal_caller(req, "bearer s3cret-token")
    with pytest.raises(AppError) as err:
        await internal_caller(req, "Bearer s3cret-token")
    assert err.value.status == 429


@pytest.mark.parametrize("run_key", ["", "a b", "x" * 65, "2026-12-05T10;drop"])
def test_run_key_validation(run_key: str) -> None:
    with pytest.raises(ValidationError):
        TriggerIn(run_key=run_key)
