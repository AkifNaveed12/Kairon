from collections.abc import Callable

import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError

from app.core import rate_limit
from app.core.errors import AppError
from app.modules.profile.schemas import ProfileUpdate


def test_health_sets_request_id_and_security_headers(client: TestClient) -> None:
    r = client.get("/health")
    assert r.json() == {"status": "ok"}
    assert len(r.headers["X-Request-ID"]) >= 8
    assert r.headers["X-Content-Type-Options"] == "nosniff"
    assert r.headers["X-Frame-Options"] == "DENY"


def test_safe_incoming_request_id_is_echoed_unsafe_is_replaced(client: TestClient) -> None:
    assert client.get("/health", headers={"X-Request-ID": "abc12345-ok"}).headers["X-Request-ID"] == "abc12345-ok"
    assert client.get("/health", headers={"X-Request-ID": "bad id\n<x>"}).headers["X-Request-ID"] != "bad id\n<x>"


def test_unknown_route_uses_error_envelope(client: TestClient) -> None:
    r = client.get("/api/v1/nope")
    assert r.status_code == 404
    assert r.json()["error"]["code"] == "NOT_FOUND"
    assert r.headers["Cache-Control"] == "no-store"


def test_validation_error_envelope_lists_fields(client: TestClient, make_token: Callable[..., str]) -> None:
    r = client.patch(
        "/api/v1/profile",
        json={"timezone": "Mars/Base", "user_id": "x"},
        headers={"Authorization": f"Bearer {make_token()}"},
    )
    assert r.status_code == 422
    error = r.json()["error"]
    assert error["code"] == "VALIDATION_ERROR"
    assert {"timezone", "user_id"} <= set(error["fields"])


def test_rate_limit_blocks_after_limit_and_resets_next_window(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(rate_limit, "_hits", {})
    limit = rate_limit.get_settings().rate_limits["auth"]
    for _ in range(limit):
        rate_limit.check_rate("auth", "u1", now=120.0)
    with pytest.raises(AppError) as e:
        rate_limit.check_rate("auth", "u1", now=125.0)
    assert e.value.status == 429 and e.value.headers == {"Retry-After": "55"}
    rate_limit.check_rate("auth", "u2", now=125.0)  # other users unaffected
    rate_limit.check_rate("auth", "u1", now=180.0)  # next window


@pytest.mark.parametrize(
    "payload",
    [
        {"timezone": "Not/AZone"},
        {"domains": ["studies", "studies"]},
        {"domains": ["hacking"]},
        {"display_name": "   "},
        {"display_name": "x" * 81},
        {"id": "00000000-0000-0000-0000-000000000000"},
    ],
)
def test_profile_update_rejects(payload: dict[str, object]) -> None:
    with pytest.raises(ValidationError):
        ProfileUpdate.model_validate(payload)


def test_profile_update_accepts_partial() -> None:
    update = ProfileUpdate.model_validate({"timezone": "Asia/Karachi", "domains": ["studies", "work"]})
    assert update.model_dump(exclude_unset=True) == {"timezone": "Asia/Karachi", "domains": ["studies", "work"]}


def test_database_url_password_is_percent_encoded() -> None:
    from app.core.config import Settings

    raw = "postgresql://postgres:p@ss:w/rd#1@db.example.supabase.co:5432/postgres"
    assert (
        Settings._encode_password(raw)
        == "postgresql://postgres:p%40ss%3Aw%2Frd%231@db.example.supabase.co:5432/postgres"
    )
    encoded = "postgresql://postgres:p%40ss@db.example.supabase.co:5432/postgres"
    assert Settings._encode_password(encoded) == encoded  # already encoded stays the same


def test_rate_limit_is_split_across_worker_processes(monkeypatch: pytest.MonkeyPatch) -> None:
    """With WEB_CONCURRENCY=4 each process allows a quarter, so one user still gets ~the configured total."""
    monkeypatch.setattr(rate_limit, "_hits", {})
    settings = rate_limit.get_settings()
    monkeypatch.setattr(settings, "web_concurrency", 4)
    share = -(-settings.rate_limits["reads"] // 4)
    for _ in range(share):
        rate_limit.check_rate("reads", "u1", now=0.0)
    with pytest.raises(AppError):
        rate_limit.check_rate("reads", "u1", now=1.0)
