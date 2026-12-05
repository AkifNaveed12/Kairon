import hashlib
import json
import re
from collections.abc import Awaitable, Callable
from datetime import datetime
from typing import Any
from uuid import UUID

from fastapi.encoders import jsonable_encoder
from fastapi.responses import JSONResponse
from sqlalchemy import func, select
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base
from app.core.errors import AppError

_IF_MATCH_RE = re.compile(r'^(?:W/)?"?(?:version-)?(\d+)"?$', re.IGNORECASE)


class IdempotencyRecord(Base):
    """Mirrors supabase/migrations/20261205000001_offline_sync.sql."""

    __tablename__ = "idempotency_records"

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    idempotency_key: Mapped[str]
    method: Mapped[str]
    path: Mapped[str]
    request_hash: Mapped[str]
    status_code: Mapped[int]
    response_body: Mapped[Any] = mapped_column(JSONB)
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())


def parse_if_match(if_match: str | None) -> int | None:
    """Parses `If-Match: "3"`, `W/"3"`, `version-3`, or `3` into an integer row version."""
    if if_match is None or not if_match.strip():
        return None
    match = _IF_MATCH_RE.match(if_match.strip())
    if match is None:
        raise AppError(422, "VALIDATION_ERROR", "Request validation failed.", {"If-Match": "Invalid version ETag."})
    version = int(match.group(1))
    if version < 1:
        raise AppError(422, "VALIDATION_ERROR", "Request validation failed.", {"If-Match": "Version must be >= 1."})
    return version


def resolve_expected_version(body_version: int | None, if_match: str | None) -> int | None:
    """Returns expected version from body or `If-Match`; conflicts if both are set and disagree."""
    header_version = parse_if_match(if_match)
    if body_version is not None and header_version is not None and body_version != header_version:
        raise AppError(409, "VERSION_CONFLICT", "Conflicting version values in header and body.")
    return header_version if header_version is not None else body_version


def _hash_payload(payload: Any) -> str:
    encoded = json.dumps(jsonable_encoder(payload), sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(encoded.encode("utf-8")).hexdigest()


async def run_idempotent[T](
    db: AsyncSession,
    *,
    user_id: UUID,
    idempotency_key: str | None,
    method: str,
    path: str,
    payload: Any,
    status_code: int,
    fn: Callable[[], Awaitable[T]],
    serialize: Callable[[T], Any] | None = None,
) -> T | JSONResponse:
    """Replays cached response for repeated `Idempotency-Key`; rejects key reuse with mismatched body."""
    if not idempotency_key:
        return await fn()

    req_hash = _hash_payload(payload)
    stmt = select(IdempotencyRecord).where(
        IdempotencyRecord.user_id == user_id,
        IdempotencyRecord.idempotency_key == idempotency_key,
        IdempotencyRecord.method == method,
        IdempotencyRecord.path == path,
    )
    existing = (await db.execute(stmt)).scalar_one_or_none()
    if existing is not None:
        if existing.request_hash != req_hash:
            raise AppError(409, "IDEMPOTENCY_KEY_CONFLICT", "Idempotency-Key was reused with different parameters.")
        return JSONResponse(content=existing.response_body, status_code=existing.status_code)

    result = await fn()
    encoded_body = jsonable_encoder(serialize(result) if serialize is not None else result)

    try:
        async with db.begin_nested():
            db.add(
                IdempotencyRecord(
                    user_id=user_id,
                    idempotency_key=idempotency_key,
                    method=method,
                    path=path,
                    request_hash=req_hash,
                    status_code=status_code,
                    response_body=encoded_body,
                )
            )
            await db.flush()
    except IntegrityError as exc:
        existing_after = (await db.execute(stmt)).scalar_one_or_none()
        if existing_after is not None:
            if existing_after.request_hash != req_hash:
                raise AppError(
                    409, "IDEMPOTENCY_KEY_CONFLICT", "Idempotency-Key was reused with different parameters."
                ) from exc
            return JSONResponse(content=existing_after.response_body, status_code=existing_after.status_code)
        raise

    return result
