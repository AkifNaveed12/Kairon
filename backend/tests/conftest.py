import os
import time
from collections.abc import Callable, Iterator
from typing import Any
from uuid import UUID, uuid4

import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import ec
from fastapi.testclient import TestClient

from app.core.config import ENV_FILE

# Unit tests never touch real secrets. Integration/security tests use backend/.env and run only with
# KAIRON_TEST_ENV=real (they skip otherwise).
REAL_ENV = os.environ.get("KAIRON_TEST_ENV") == "real" and ENV_FILE.exists()
if not REAL_ENV:
    for name, value in {
        "APP_ENV": "test",
        "SUPABASE_URL": "https://example.supabase.co",
        "SUPABASE_SERVICE_ROLE_KEY": "test",
        "DATABASE_URL": "postgresql://u:p@127.0.0.1:1/db",
        "TOKEN_ENCRYPTION_KEY": "test",
        "OAUTH_STATE_SIGNING_KEY": "test",
    }.items():
        os.environ[name] = value

from app.core import auth  # noqa: E402
from app.core.config import get_settings  # noqa: E402
from app.main import create_app  # noqa: E402

SIGNING_KEY = ec.generate_private_key(ec.SECP256R1())


PUBLIC_JWK = jwt.PyJWK.from_json(jwt.algorithms.ECAlgorithm.to_jwk(SIGNING_KEY.public_key()))


class _StubJwks:
    def get_signing_key_from_jwt(self, token: str) -> jwt.PyJWK:
        jwt.get_unverified_header(token)  # malformed tokens fail here, as with the real client
        return PUBLIC_JWK


@pytest.fixture
def make_token() -> Callable[..., str]:
    """Signs a Supabase-shaped access token with a local key that the patched JWKS client trusts."""

    def _make(user_id: UUID | None = None, key: Any = SIGNING_KEY, **overrides: Any) -> str:
        base = get_settings().supabase_base
        claims = {
            "sub": str(user_id or uuid4()),
            "aud": "authenticated",
            "iss": f"{base}/auth/v1",
            "exp": int(time.time()) + 300,
            "email": "user@example.com",
            "role": "authenticated",
        } | overrides
        return jwt.encode({k: v for k, v in claims.items() if v is not None}, key, algorithm="ES256")

    return _make


@pytest.fixture
def client(monkeypatch: pytest.MonkeyPatch) -> Iterator[TestClient]:
    monkeypatch.setattr(auth, "get_jwks_client", lambda: _StubJwks())
    with TestClient(create_app()) as c:
        yield c
