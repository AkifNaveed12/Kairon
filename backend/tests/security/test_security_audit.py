"""Phase 24 security audit test suite: auth enforcement, OAuth replay/rate-limit, upload & error safety."""

from collections.abc import Callable
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

from app.core import rate_limit
from app.core.errors import AppError
from app.modules.files.service import validate_timetable_upload
from app.modules.integrations.security import create_oauth_state, verify_oauth_state


@pytest.mark.parametrize(
    ("method", "path"),
    [
        ("GET", "/api/v1/profile"),
        ("PATCH", "/api/v1/profile"),
        ("GET", "/api/v1/account/export"),
        ("DELETE", "/api/v1/account"),
        ("GET", "/api/v1/goals"),
        ("GET", "/api/v1/roadmaps/items"),
        ("GET", "/api/v1/tasks"),
        ("GET", "/api/v1/dashboard"),
        ("GET", "/api/v1/analytics/overview"),
        ("GET", "/api/v1/personalization"),
        ("GET", "/api/v1/notifications"),
        ("GET", "/api/v1/integrations"),
    ],
)
def test_protected_endpoints_require_bearer_auth(client: TestClient, method: str, path: str) -> None:
    res = client.request(method, path)
    assert res.status_code == 401
    err = res.json()["error"]
    assert err["code"] == "AUTH_REQUIRED"
    assert "token" not in err["message"].lower() or "authorization" in err["message"].lower()


def test_tampered_bearer_token_and_mass_assignment_rejected(client: TestClient, make_token: Callable[..., str]) -> None:
    bad = client.get("/api/v1/profile", headers={"Authorization": "Bearer not.a.jwt"})
    assert bad.status_code == 401
    assert bad.json()["error"]["code"] == "AUTH_INVALID"

    # Attempting to overwrite primary id or user_id is rejected cleanly with 422.
    valid = client.patch(
        "/api/v1/profile",
        headers={"Authorization": f"Bearer {make_token()}"},
        json={"id": str(uuid4()), "display_name": "attacker"},
    )
    assert valid.status_code == 422
    assert valid.json()["error"]["code"] == "VALIDATION_ERROR"


def test_oauth_callback_rate_limited_and_rejects_replay(client: TestClient, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(rate_limit, "_hits", {})
    uid = uuid4()
    state = create_oauth_state(uid, "github", "verifier-value-at-least-43-characters-long-xxxx")
    assert verify_oauth_state(state, "github")[0] == uid
    with pytest.raises(AppError) as replay:
        verify_oauth_state(state, "github")
    assert replay.value.code == "INVALID_OAUTH_STATE"

    # Flood callback beyond auth limit -> 429 RATE_LIMITED with Retry-After header.
    limit = rate_limit.get_settings().rate_limits["auth"]
    for _ in range(limit):
        r = client.get("/api/v1/integrations/github/callback?code=c&state=bad")
        assert r.status_code in (400, 429)
    blocked = client.get("/api/v1/integrations/github/callback?code=c&state=bad")
    assert blocked.status_code == 429
    assert blocked.json()["error"]["code"] == "RATE_LIMITED"


def test_security_headers_and_file_upload_safety(client: TestClient) -> None:
    res = client.get("/health")
    assert res.headers["X-Content-Type-Options"] == "nosniff"
    assert res.headers["X-Frame-Options"] == "DENY"
    assert res.headers["Referrer-Policy"] == "no-referrer"

    # Mismatched PNG extension over raw executable header rejected.
    with pytest.raises(AppError) as exe_err:
        validate_timetable_upload("payload.png", "image/png", b"MZ\x90\x00" + b"\x00" * 32)
    assert exe_err.value.status == 422
