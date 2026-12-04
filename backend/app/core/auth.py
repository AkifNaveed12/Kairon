from dataclasses import dataclass
from functools import lru_cache
from uuid import UUID

import jwt
from fastapi import Request
from fastapi.concurrency import run_in_threadpool

from app.core.config import get_settings
from app.core.errors import AppError


@dataclass(frozen=True)
class CurrentUser:
    id: UUID
    email: str | None


@lru_cache
def get_jwks_client() -> jwt.PyJWKClient:
    # Caches keys; an unknown `kid` triggers a refetch (key rotation).
    return jwt.PyJWKClient(f"{get_settings().supabase_base}/auth/v1/.well-known/jwks.json", lifespan=600, timeout=5)


def verify_token(token: str) -> CurrentUser:
    """Verifies a Supabase access token (B5). Raises AppError(401) on any failure."""
    base = get_settings().supabase_base
    try:
        key = get_jwks_client().get_signing_key_from_jwt(token)
        claims = jwt.decode(
            token,
            key,
            algorithms=["ES256", "RS256"],
            audience="authenticated",
            issuer=f"{base}/auth/v1",
            leeway=5,
            options={"require": ["exp", "sub", "aud", "iss"]},
        )
        return CurrentUser(id=UUID(claims["sub"]), email=claims.get("email"))
    except (jwt.PyJWTError, ValueError, KeyError, TypeError):
        raise AppError(401, "AUTH_INVALID", "Authentication token is invalid or expired.") from None


async def current_user(request: Request) -> CurrentUser:
    header = request.headers.get("Authorization", "")
    scheme, _, token = header.partition(" ")
    if scheme.lower() != "bearer" or not token:
        raise AppError(401, "AUTH_REQUIRED", "Authentication is required.")
    # JWKS fetch is blocking network I/O on a cache miss.
    user = await run_in_threadpool(verify_token, token.strip())
    request.state.user_id = user.id
    return user
