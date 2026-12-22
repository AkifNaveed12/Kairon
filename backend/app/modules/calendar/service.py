from datetime import datetime, timedelta
from typing import Any
from uuid import UUID

from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.modules.calendar.domain import EventSpec, Occurrence, conflict_window, expand, first_overlap
from app.modules.calendar.models import CalendarEvent
from app.modules.calendar.schemas import CalendarEventCreate, CalendarEventUpdate
from app.modules.profile import service as profile_service
from app.shared.ownership import apply_changes, get_owned
from app.shared.pagination import PageParams, paginate

MAX_OCCURRENCE_RANGE = timedelta(days=62)
NOT_FOUND = "CALENDAR_EVENT_NOT_FOUND"


def _spec(e: CalendarEvent) -> EventSpec:
    weekdays = frozenset(e.recurrence_weekdays) if e.recurrence_weekdays else None
    return EventSpec(
        e.id, e.title, e.start_at, e.end_at, e.timezone, weekdays, e.recurrence_until, e.is_fixed, e.source
    )


async def _events_touching(
    db: AsyncSession, user_id: UUID, start: datetime, end: datetime, fixed_only: bool = False
) -> list[CalendarEvent]:
    """Definitions that can produce an occurrence in [start, end): one-offs by overlap, recurring by date range."""
    query = select(CalendarEvent).where(
        CalendarEvent.user_id == user_id,
        CalendarEvent.start_at < end,
        or_(
            CalendarEvent.recurrence_weekdays.is_not(None)
            & (
                CalendarEvent.recurrence_until.is_(None)
                | (CalendarEvent.recurrence_until >= (start - timedelta(days=1)).date())
            ),
            CalendarEvent.end_at > start,
        ),
    )
    if fixed_only:
        query = query.where(CalendarEvent.is_fixed.is_(True))
    return list((await db.execute(query)).scalars())


async def occurrences(
    db: AsyncSession, user_id: UUID, start: datetime, end: datetime, fixed_only: bool = False
) -> list[Occurrence]:
    """Every occurrence in [start, end), sorted. Other modules (availability, scheduler) read time through this."""
    if end <= start or end - start > MAX_OCCURRENCE_RANGE:
        raise AppError(422, "INVALID_RANGE", "Range must be positive and at most 62 days.")
    events = await _events_touching(db, user_id, start, end, fixed_only)
    return sorted((o for e in events for o in expand(_spec(e), start, end)), key=lambda o: o.start_at)


MAX_REPEATING_FIXED = timedelta(hours=16)


def _validate(spec: EventSpec) -> None:
    fields: dict[str, str] = {}
    if spec.end_at <= spec.start_at:
        fields["end_at"] = "End must be after start."
    elif spec.end_at - spec.start_at > timedelta(hours=24):
        fields["end_at"] = "An event can last at most 24 hours."
    elif spec.is_fixed and spec.weekdays and spec.end_at - spec.start_at > MAX_REPEATING_FIXED:
        # A weekly 17h "class" is nearly always a 4:30 AM/PM slip, and it silently starves the planner.
        fields["end_at"] = "A repeating commitment can last at most 16 hours. Check AM/PM on the end time."
    if spec.until is not None and not spec.weekdays:
        fields["recurrence_until"] = "Only repeating events can have an end date."
    if spec.until is not None and spec.until < spec.start_at.date() - timedelta(days=1):
        fields["recurrence_until"] = "Repeat end date is before the first occurrence."
    if fields:
        raise AppError(422, "VALIDATION_ERROR", "Request validation failed.", fields)


async def _check_conflicts(db: AsyncSession, user_id: UUID, spec: EventSpec) -> None:
    """Fixed commitments can't overlap each other (they are hard constraints for the scheduler)."""
    if not spec.is_fixed:
        return
    start, end = conflict_window(spec)
    others = [e for e in await _events_touching(db, user_id, start, end, fixed_only=True) if e.id != spec.id]
    clash = first_overlap(expand(spec, start, end), [o for e in others for o in expand(_spec(e), start, end)])
    if clash:
        mine, theirs = clash
        raise AppError(
            409,
            "SCHEDULE_CONFLICT",
            f"Overlaps “{theirs.title}”.",
            {
                "conflict_event_id": str(theirs.event_id),
                "conflict_start_at": theirs.start_at.isoformat(),
                "start_at": mine.start_at.isoformat(),
            },
        )


async def list_events(
    db: AsyncSession, user_id: UUID, params: PageParams, source: str | None, fixed: bool | None
) -> dict[str, Any]:
    query = select(CalendarEvent).where(CalendarEvent.user_id == user_id)
    if source is not None:
        query = query.where(CalendarEvent.source == source)
    if fixed is not None:
        query = query.where(CalendarEvent.is_fixed.is_(fixed))
    return await paginate(db, query.order_by(CalendarEvent.start_at, CalendarEvent.id), params)


async def get_event(db: AsyncSession, user_id: UUID, event_id: UUID) -> CalendarEvent:
    return await get_owned(db, CalendarEvent, event_id, user_id, NOT_FOUND)


async def create_event(db: AsyncSession, user_id: UUID, body: CalendarEventCreate) -> CalendarEvent:
    values = body.model_dump()
    values["timezone"] = values["timezone"] or (await profile_service.get_profile(db, user_id)).timezone
    event = CalendarEvent(user_id=user_id, **values)
    spec = _spec(event)
    _validate(spec)
    await _check_conflicts(db, user_id, spec)
    db.add(event)
    await db.flush()
    if event.is_fixed:
        from app.modules.rescheduling import service as rescheduling_service

        await rescheduling_service.trigger_for_mutation(
            db,
            user_id,
            reason="calendar_changed",
            trigger_label=f"added fixed event '{event.title}'",
            pivot_at=event.start_at,
        )
    return event


async def update_event(db: AsyncSession, user_id: UUID, event_id: UUID, body: CalendarEventUpdate) -> CalendarEvent:
    event = await get_event(db, user_id, event_id)
    changes = body.model_dump(exclude_unset=True)
    version = changes.pop("version", None)
    if version is not None and version != event.version:
        raise AppError(409, "VERSION_CONFLICT", "This event changed elsewhere. Refresh and try again.")
    timetable_class = event.source == "import" and (event.external_id or "").startswith("timetable:")
    if event.source != "manual" and not timetable_class and changes.keys() - {"is_fixed"}:
        raise AppError(409, "PROVIDER_OWNED", "Edit this event in its source calendar.")
    for key in ("title", "start_at", "end_at", "timezone", "is_fixed"):
        if key in changes and changes[key] is None:
            raise AppError(422, "VALIDATION_ERROR", "Request validation failed.", {key: "Cannot be null."})
    apply_changes(event, changes)
    spec = _spec(event)
    _validate(spec)
    await _check_conflicts(db, user_id, spec)
    event.version += 1
    await db.flush()
    if event.is_fixed or "is_fixed" in changes or "start_at" in changes or "end_at" in changes:
        from app.modules.rescheduling import service as rescheduling_service

        await rescheduling_service.trigger_for_mutation(
            db,
            user_id,
            reason="calendar_changed",
            trigger_label=f"updated event '{event.title}'",
            pivot_at=event.start_at,
        )
    return event


async def delete_event(db: AsyncSession, user_id: UUID, event_id: UUID) -> None:
    event = await get_event(db, user_id, event_id)
    was_fixed, title, start_at = event.is_fixed, event.title, event.start_at
    await db.delete(event)
    await db.flush()
    if was_fixed:
        from app.modules.rescheduling import service as rescheduling_service

        await rescheduling_service.trigger_for_mutation(
            db,
            user_id,
            reason="calendar_changed",
            trigger_label=f"removed fixed event '{title}'",
            pivot_at=start_at,
        )
