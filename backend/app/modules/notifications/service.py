"""Phase 20 — in-app notifications (planning.md §35, doc 16 §42 outbox rules; no remote push, decision B7).

`notify()` is the outbox: producers call it inside their own transaction, so a notification exists only if the
change that caused it committed. It applies preferences, dedupe, a daily frequency cap and quiet hours.
"""

from datetime import UTC, datetime, time, timedelta
from typing import Any
from uuid import UUID
from zoneinfo import ZoneInfo

from sqlalchemy import func, select, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.modules.notifications.models import Notification, NotificationPreferences
from app.modules.notifications.schemas import NotificationFeedOut, NotificationOut, PreferencesIn, PreferencesOut
from app.modules.profile.models import Profile

DAILY_CAP = 5  # per category per rolling 24 h
TTL = timedelta(days=14)


def quiet_until(now: datetime, tz: str, start: time | None, end: time | None) -> datetime:
    """`now`, or the end of the quiet window (user's local time) if `now` falls inside it. Handles overnight windows."""
    if start is None or end is None:
        return now
    zone = ZoneInfo(tz)
    local = now.astimezone(zone)
    t = local.time().replace(tzinfo=None)
    inside = start <= t < end if start < end else (t >= start or t < end)
    if not inside:
        return now
    day = local.date() if (start < end or t < end) else local.date() + timedelta(days=1)
    return datetime.combine(day, end, tzinfo=zone).astimezone(UTC)


async def _prefs(db: AsyncSession, user_id: UUID) -> NotificationPreferences | None:
    return await db.get(NotificationPreferences, user_id)


async def notify(
    db: AsyncSession,
    user_id: UUID,
    category: str,
    title: str,
    *,
    dedupe_key: str,
    body: str | None = None,
    deep_link: str | None = None,
    payload: dict[str, Any] | None = None,
    now: datetime | None = None,
) -> bool:
    """Queues one notification. Returns False when disabled, over the daily cap, or a duplicate."""
    now = now or datetime.now(UTC)
    prefs = await _prefs(db, user_id)
    if prefs is not None and category in prefs.disabled_categories:
        return False
    recent = (
        await db.execute(
            select(func.count()).where(
                Notification.user_id == user_id,
                Notification.category == category,
                Notification.created_at > now - timedelta(hours=24),
            )
        )
    ).scalar_one()
    if recent >= DAILY_CAP:
        return False
    visible_at = now
    if prefs is not None and prefs.quiet_hours_start is not None:
        tz = (await db.execute(select(Profile.timezone).where(Profile.id == user_id))).scalar_one_or_none() or "UTC"
        visible_at = quiet_until(now, tz, prefs.quiet_hours_start, prefs.quiet_hours_end)
    result = await db.execute(
        insert(Notification)
        .values(
            user_id=user_id,
            category=category,
            title=title[:120],
            body=body[:500] if body else None,
            payload=payload or {},
            deep_link=deep_link,
            dedupe_key=dedupe_key[:200],
            visible_at=visible_at,
            expires_at=visible_at + TTL,
        )
        .on_conflict_do_nothing(index_elements=["user_id", "dedupe_key"])
        .returning(Notification.id)
    )
    return result.first() is not None


async def notify_reauth(db: AsyncSession, user_id: UUID, provider: str, label: str) -> None:
    """One 'reconnect' notice per provider per day."""
    await notify(
        db,
        user_id,
        "integration",
        f"Reconnect {label}",
        body=f"{label} stopped accepting Kairon's access. Your plan is unaffected; reconnect in Settings.",
        deep_link="/settings",
        dedupe_key=f"integration:{provider}:reauth:{datetime.now(UTC).date().isoformat()}",
        payload={"provider": provider},
    )


def _visible(user_id: UUID, now: datetime) -> list[Any]:
    return [
        Notification.user_id == user_id,
        Notification.dismissed_at.is_(None),
        Notification.visible_at <= now,
        Notification.expires_at > now,
    ]


async def feed(db: AsyncSession, user_id: UUID, *, limit: int = 50) -> NotificationFeedOut:
    now = datetime.now(UTC)
    rows = (
        await db.execute(
            select(Notification).where(*_visible(user_id, now)).order_by(Notification.visible_at.desc()).limit(limit)
        )
    ).scalars()
    unread = (
        await db.execute(select(func.count()).where(*_visible(user_id, now), Notification.read_at.is_(None)))
    ).scalar_one()
    return NotificationFeedOut(items=[NotificationOut.model_validate(r) for r in rows], unread_count=unread)


async def _mark(db: AsyncSession, user_id: UUID, notification_id: UUID, **values: datetime) -> None:
    result = await db.execute(
        update(Notification)
        .where(Notification.id == notification_id, Notification.user_id == user_id)
        .values(**values)
        .returning(Notification.id)
    )
    if result.first() is None:
        raise AppError(404, "NOT_FOUND", "Notification not found.")


async def mark_read(db: AsyncSession, user_id: UUID, notification_id: UUID) -> None:
    await _mark(db, user_id, notification_id, read_at=func.coalesce(Notification.read_at, func.now()))  # type: ignore[arg-type]


async def dismiss(db: AsyncSession, user_id: UUID, notification_id: UUID) -> None:
    await _mark(db, user_id, notification_id, dismissed_at=datetime.now(UTC))


async def mark_all_read(db: AsyncSession, user_id: UUID) -> int:
    result = await db.execute(
        update(Notification)
        .where(*_visible(user_id, datetime.now(UTC)), Notification.read_at.is_(None))
        .values(read_at=func.now())
        .returning(Notification.id)
    )
    return len(result.all())


async def get_preferences(db: AsyncSession, user_id: UUID) -> PreferencesOut:
    p = await _prefs(db, user_id)
    if p is None:
        return PreferencesOut()
    return PreferencesOut.model_validate(
        {
            "disabled_categories": p.disabled_categories,
            "quiet_hours_start": p.quiet_hours_start,
            "quiet_hours_end": p.quiet_hours_end,
        }
    )


async def set_preferences(db: AsyncSession, user_id: UUID, body: PreferencesIn) -> PreferencesOut:
    values = {
        "disabled_categories": sorted(set(body.disabled_categories)),
        "quiet_hours_start": body.quiet_hours_start,
        "quiet_hours_end": body.quiet_hours_end,
    }
    await db.execute(
        insert(NotificationPreferences)
        .values(user_id=user_id, **values)
        .on_conflict_do_update(index_elements=["user_id"], set_=values)
    )
    await db.flush()
    db.expire_all()
    return await get_preferences(db, user_id)
