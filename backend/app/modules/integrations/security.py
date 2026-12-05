import base64
import hashlib
import secrets
from datetime import UTC, datetime, timedelta
from typing import Any
from uuid import UUID

import jwt
from cryptography.fernet import Fernet, InvalidToken
from sqlalchemy import delete
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import Mapped, mapped_column

from app.core.config import get_settings
from app.core.database import Base
from app.core.errors import AppError

_OAUTH_AUD_PREFIX = "kairon:oauth:"
_USED_STATES: dict[str, float] = {}


class OAuthConsumedState(Base):
    """Mirrors supabase/migrations/20261205000013_security_hardening.sql."""

    __tablename__ = "oauth_consumed_states"

    nonce: Mapped[str] = mapped_column(primary_key=True)
    expires_at: Mapped[datetime]


def _fernet() -> Fernet:
    raw = get_settings().token_encryption_key.encode("utf-8")
    try:
        decoded = base64.urlsafe_b64decode(raw)
        if len(decoded) == 32:
            return Fernet(raw)
    except (ValueError, TypeError):
        return Fernet(base64.urlsafe_b64encode(hashlib.sha256(raw).digest()))
    return Fernet(base64.urlsafe_b64encode(hashlib.sha256(raw).digest()))


def encrypt_token(plaintext: str) -> str:
    return _fernet().encrypt(plaintext.encode("utf-8")).decode("ascii")


def decrypt_token(ciphertext: str) -> str:
    try:
        return _fernet().decrypt(ciphertext.encode("ascii")).decode("utf-8")
    except InvalidToken as exc:
        raise AppError(409, "REAUTHORIZATION_REQUIRED", "Stored credentials could not be read. Reconnect.") from exc


def generate_pkce_pair() -> tuple[str, str]:
    """Returns `(code_verifier, code_challenge)` per RFC 7636 S256."""
    verifier = secrets.token_urlsafe(48)
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode("ascii")).digest()).rstrip(b"=").decode("ascii")
    return verifier, challenge


def _hmac_state_key() -> bytes:
    return hashlib.sha256(get_settings().oauth_state_signing_key.encode("utf-8")).digest()


def create_oauth_state(user_id: UUID, provider: str, code_verifier: str, *, ttl_seconds: int = 600) -> str:
    now = datetime.now(UTC)
    payload = {
        "sub": str(user_id),
        "aud": f"{_OAUTH_AUD_PREFIX}{provider}",
        "jti": secrets.token_hex(16),
        "cv": code_verifier,
        "iat": int(now.timestamp()),
        "exp": int((now + timedelta(seconds=ttl_seconds)).timestamp()),
    }
    return str(jwt.encode(payload, _hmac_state_key(), algorithm="HS256"))


def _decode_state(state: str, provider: str) -> tuple[UUID, str, str, datetime]:
    try:
        claims: dict[str, Any] = jwt.decode(
            state,
            _hmac_state_key(),
            algorithms=["HS256"],
            audience=f"{_OAUTH_AUD_PREFIX}{provider}",
        )
        user_id = UUID(str(claims["sub"]))
        jti = str(claims["jti"])
        verifier = str(claims["cv"])
        exp_dt = datetime.fromtimestamp(float(claims["exp"]), tz=UTC)
    except Exception as exc:
        raise AppError(
            400, "INVALID_OAUTH_STATE", "Invalid or expired authorization state. Start connect again."
        ) from exc
    return user_id, jti, verifier, exp_dt


def verify_oauth_state(state: str, provider: str) -> tuple[UUID, str]:
    """In-memory state verification for isolated unit tests; production callbacks use `consume_oauth_state`."""
    user_id, jti, verifier, exp_dt = _decode_state(state, provider)
    now_ts = datetime.now(UTC).timestamp()
    for old_jti in [k for k, exp_ts in _USED_STATES.items() if exp_ts < now_ts]:
        _USED_STATES.pop(old_jti, None)
    if jti in _USED_STATES:
        raise AppError(400, "INVALID_OAUTH_STATE", "Authorization link was already used. Start connect again.")
    _USED_STATES[jti] = exp_dt.timestamp()
    return user_id, verifier


async def consume_oauth_state(db: AsyncSession, state: str, provider: str) -> tuple[UUID, str]:
    """Verifies signed OAuth state and consumes its nonce atomically in Postgres (multi-worker safe)."""
    user_id, jti, verifier, exp_dt = _decode_state(state, provider)
    now = datetime.now(UTC)
    await db.execute(delete(OAuthConsumedState).where(OAuthConsumedState.expires_at < now))
    inserted = (
        await db.execute(
            pg_insert(OAuthConsumedState)
            .values(nonce=jti, expires_at=exp_dt)
            .on_conflict_do_nothing(index_elements=["nonce"])
            .returning(OAuthConsumedState.nonce)
        )
    ).scalar_one_or_none()
    if inserted is None:
        raise AppError(400, "INVALID_OAUTH_STATE", "Authorization link was already used. Start connect again.")
    return user_id, verifier
