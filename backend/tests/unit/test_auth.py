import time
from collections.abc import Callable
from types import SimpleNamespace
from uuid import uuid4

import pytest
from cryptography.hazmat.primitives.asymmetric import ec
from fastapi.testclient import TestClient

from app.core.database import get_session
from app.modules.profile import service

PROFILE_URL = "/api/v1/profile"


def _assert_error(response: object, status: int, code: str) -> None:
    assert response.status_code == status  # type: ignore[attr-defined]
    body = response.json()  # type: ignore[attr-defined]
    assert body["error"]["code"] == code
    assert body["error"]["request_id"] == response.headers["X-Request-ID"]  # type: ignore[attr-defined]


def test_missing_token_is_401_auth_required(client: TestClient) -> None:
    _assert_error(client.get(PROFILE_URL), 401, "AUTH_REQUIRED")
    _assert_error(client.get(PROFILE_URL, headers={"Authorization": "Basic abc"}), 401, "AUTH_REQUIRED")


@pytest.mark.parametrize(
    "overrides",
    [
        {"exp": int(time.time()) - 10},  # expired
        {"aud": "anon"},  # wrong audience
        {"iss": "https://evil.example/auth/v1"},  # wrong issuer
        {"sub": "not-a-uuid"},
        {"sub": None},  # missing subject
    ],
)
def test_bad_claims_are_401(client: TestClient, make_token: Callable[..., str], overrides: dict[str, object]) -> None:
    token = make_token(**overrides)
    _assert_error(client.get(PROFILE_URL, headers={"Authorization": f"Bearer {token}"}), 401, "AUTH_INVALID")


def test_forged_signature_is_401(client: TestClient, make_token: Callable[..., str]) -> None:
    token = make_token(key=ec.generate_private_key(ec.SECP256R1()))
    _assert_error(client.get(PROFILE_URL, headers={"Authorization": f"Bearer {token}"}), 401, "AUTH_INVALID")


def test_garbage_and_alg_none_are_401(client: TestClient) -> None:
    for token in ("garbage", "eyJhbGciOiJub25lIn0.eyJzdWIiOiJ4In0."):
        _assert_error(client.get(PROFILE_URL, headers={"Authorization": f"Bearer {token}"}), 401, "AUTH_INVALID")


def test_valid_token_reaches_service_with_sub_as_user_id(
    client: TestClient, make_token: Callable[..., str], monkeypatch: pytest.MonkeyPatch
) -> None:
    user_id = uuid4()
    seen: list[object] = []

    async def fake_get_profile(db: object, uid: object) -> SimpleNamespace:
        seen.append(uid)
        return SimpleNamespace(
            id=uid,
            display_name="A",
            avatar_url=None,
            timezone="UTC",
            domains=[],
            onboarding_completed=False,
            preferences={},
            created_at="2026-12-03T00:00:00Z",
            updated_at="2026-12-03T00:00:00Z",
        )

    async def no_db() -> object:
        yield None

    monkeypatch.setattr(service, "get_profile", fake_get_profile)
    client.app.dependency_overrides[get_session] = no_db  # type: ignore[attr-defined]
    response = client.get(PROFILE_URL, headers={"Authorization": f"Bearer {make_token(user_id=user_id)}"})
    assert response.status_code == 200
    assert response.json()["id"] == str(user_id)
    assert seen == [user_id]
