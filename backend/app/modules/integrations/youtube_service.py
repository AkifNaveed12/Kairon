"""Phase 19 — YouTube: search, metadata, and video/playlist resources (planning.md §34).

Server-side API key, shared metadata cache, dedupe by video/playlist id. Watch progress stays user-reported.
"""

import hashlib
from collections.abc import Awaitable, Callable
from datetime import UTC, datetime, timedelta
from typing import Any
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.database import get_sessionmaker
from app.core.errors import AppError
from app.modules.integrations.models import YouTubeCache
from app.modules.integrations.providers.errors import ProviderUnavailableError, ResourceGoneError
from app.modules.integrations.providers.youtube.adapter import Kind, YouTubeMeta, YouTubePort, parse_youtube_url
from app.modules.integrations.schemas import YouTubeItemOut, YouTubeSaveIn
from app.modules.integrations.service import user_token
from app.modules.resources import service as resources_service
from app.modules.resources.domain import provider
from app.modules.resources.models import Resource
from app.modules.resources.schemas import ResourceCreate, ResourceOut

META_TTL = timedelta(days=7)  # titles/durations rarely change
SEARCH_TTL = timedelta(hours=6)  # a search costs 100 quota units
MISSING_TTL = timedelta(days=1)  # deleted/private videos: don't ask again on every click


async def _key(db: AsyncSession, user_id: UUID | None) -> str:
    key = (await user_token(db, user_id, "youtube") if user_id else None) or get_settings().youtube_api_key
    if not key:
        raise AppError(503, "INTEGRATION_NOT_CONFIGURED", "YouTube search is not configured on this server.")
    return key


async def _cached(
    db: AsyncSession, key: str, ttl: timedelta, fetch: Callable[[], Awaitable[dict[str, Any]]]
) -> dict[str, Any]:
    now = datetime.now(UTC)
    row = (await db.execute(select(YouTubeCache).where(YouTubeCache.key == key))).scalar_one_or_none()
    if row is not None and now - row.fetched_at < (MISSING_TTL if row.data.get("missing") else ttl):
        return row.data
    try:
        data = await fetch()
    except ResourceGoneError:
        data = {"missing": True}
    except ProviderUnavailableError as exc:
        if row is not None and not row.data.get("missing"):
            return row.data  # stale beats nothing during an outage or quota exhaustion
        raise AppError(503, "PROVIDER_UNAVAILABLE", str(exc)) from exc
    # Own transaction: the cache must survive even when the request then fails (e.g. 404 for a deleted video).
    stmt = insert(YouTubeCache).values(key=key, data=data, fetched_at=now)
    async with get_sessionmaker().begin() as cache_db:
        await cache_db.execute(
            stmt.on_conflict_do_update(index_elements=["key"], set_={"data": data, "fetched_at": now})
        )
    return data


def _from_json(d: dict[str, Any]) -> YouTubeMeta:
    fields: dict[str, Any] = {k: d.get(k) for k in YouTubeMeta.__dataclass_fields__}
    return YouTubeMeta(**fields)


async def _saved(db: AsyncSession, user_id: UUID, ids: list[str]) -> dict[str, UUID]:
    if not ids:
        return {}
    yt_id = Resource.metadata_["youtube"]["id"].astext
    rows = await db.execute(select(yt_id, Resource.id).where(Resource.user_id == user_id, yt_id.in_(ids)))
    return {str(i): rid for i, rid in rows}


def _out(m: YouTubeMeta, saved: dict[str, UUID]) -> YouTubeItemOut:
    return YouTubeItemOut(**m.to_json(), url=m.url, saved_resource_id=saved.get(m.id))


async def search(
    db: AsyncSession, user_id: UUID, query: str, kind: Kind | None, *, adapter: YouTubePort
) -> list[YouTubeItemOut]:
    api_key = await _key(db, user_id)
    q = " ".join(query.split()).lower()
    key = f"search:{kind or 'any'}:{hashlib.sha256(q.encode()).hexdigest()}"

    async def fetch() -> dict[str, Any]:
        return {"items": [m.to_json() for m in await adapter.search(api_key, q, kind)]}

    items = [_from_json(d) for d in (await _cached(db, key, SEARCH_TTL, fetch)).get("items", [])]
    saved = await _saved(db, user_id, [m.id for m in items])
    return [_out(m, saved) for m in items]


async def metadata(db: AsyncSession, url: str, *, adapter: YouTubePort, user_id: UUID | None = None) -> YouTubeMeta:
    ref = parse_youtube_url(url)
    if ref is None:
        raise AppError(
            422, "VALIDATION_ERROR", "Paste a YouTube video or playlist link.", {"url": "Not a YouTube link."}
        )
    api_key = await _key(db, user_id)
    kind, external_id = ref

    async def fetch() -> dict[str, Any]:
        return (await adapter.lookup(api_key, kind, external_id)).to_json()

    data = await _cached(db, f"{kind}:{external_id}", META_TTL, fetch)
    if data.get("missing"):
        raise AppError(404, "YOUTUBE_NOT_FOUND", "That video or playlist is private, deleted or doesn't exist.")
    return _from_json(data)


def _youtube_fields(m: YouTubeMeta) -> dict[str, Any]:
    info = {k: v for k, v in m.to_json().items() if k in ("kind", "id", "channel", "duration_seconds", "item_count")}
    return {"type": "video" if m.kind == "video" else "course", "metadata": {"youtube": info}}


async def save(
    db: AsyncSession, user_id: UUID, body: YouTubeSaveIn, *, adapter: YouTubePort
) -> tuple[ResourceOut, bool]:
    """Create-or-get: the same video/playlist is saved once per user (returns the existing resource)."""
    meta = await metadata(db, body.url, adapter=adapter, user_id=user_id)
    existing = (await _saved(db, user_id, [meta.id])).get(meta.id)
    if existing is not None:
        return await resources_service.get_resource(db, user_id, existing), False
    fields = _youtube_fields(meta)
    create = ResourceCreate(
        title=meta.title,
        url=meta.url,
        goal_ids=[body.goal_id] if body.goal_id else [],
        type=fields["type"],
        metadata=fields["metadata"],
    )
    return await resources_service.create_resource(db, user_id, create), True


async def enrich(db: AsyncSession, user_id: UUID, resource_id: UUID, *, adapter: YouTubePort) -> ResourceOut:
    """Fills type, duration/item count and (if still the default host name) the title of an existing YouTube link."""
    res = await resources_service.get_resource(db, user_id, resource_id)  # 404 for other users' ids
    if not res.url or parse_youtube_url(res.url) is None:
        raise AppError(422, "VALIDATION_ERROR", "This resource isn't a YouTube link.", {"url": "Not a YouTube link."})
    meta = await metadata(db, res.url, adapter=adapter, user_id=user_id)
    row = (await db.execute(select(Resource).where(Resource.id == resource_id))).scalar_one()
    fields = _youtube_fields(meta)
    row.type = fields["type"]
    row.metadata_ = {**row.metadata_, **fields["metadata"]}
    if row.title == provider(res.url):  # never overwrite a title the user typed
        row.title = meta.title
    await db.flush()
    return await resources_service.get_resource(db, user_id, resource_id)
