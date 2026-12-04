"""Recurrence expansion and overlap checks for calendar events. Pure functions — no I/O."""

from bisect import bisect_left
from dataclasses import dataclass
from datetime import date, datetime, timedelta
from uuid import UUID
from zoneinfo import ZoneInfo

from app.shared.time import days, local_date, local_datetime

MAX_RECURRENCE_HORIZON = timedelta(days=182)  # conflict checks look this far ahead for open-ended rules


@dataclass(frozen=True)
class EventSpec:
    id: UUID | None
    title: str
    start_at: datetime  # first occurrence (sets the local time of day and the earliest date)
    end_at: datetime
    timezone: str
    weekdays: frozenset[int] | None = None  # ISO weekdays; None = one-off
    until: date | None = None
    is_fixed: bool = True
    source: str = "manual"


@dataclass(frozen=True)
class Occurrence:
    event_id: UUID | None
    title: str
    start_at: datetime
    end_at: datetime
    is_fixed: bool
    source: str
    recurring: bool


def expand(event: EventSpec, window_start: datetime, window_end: datetime) -> list[Occurrence]:
    """Occurrences overlapping [window_start, window_end). Local wall-clock times are kept across DST changes."""

    def occ(start: datetime, end: datetime) -> Occurrence:
        return Occurrence(event.id, event.title, start, end, event.is_fixed, event.source, event.weekdays is not None)

    if not event.weekdays:
        overlaps = event.start_at < window_end and event.end_at > window_start
        return [occ(event.start_at, event.end_at)] if overlaps else []

    tz = ZoneInfo(event.timezone)
    local_start, local_end = event.start_at.astimezone(tz), event.end_at.astimezone(tz)
    spans_days = (local_end.date() - local_start.date()).days
    first = max(local_start.date(), local_date(window_start, tz) - timedelta(days=1))
    last = local_date(window_end, tz)
    if event.until is not None:
        last = min(last, event.until)

    result = []
    for day in days(first, last):
        if day.isoweekday() not in event.weekdays:
            continue
        start = local_datetime(day, local_start.time(), tz)
        end = local_datetime(day + timedelta(days=spans_days), local_end.time(), tz)
        if start < window_end and end > window_start and end > start:
            result.append(occ(start, end))
    return result


def conflict_window(event: EventSpec) -> tuple[datetime, datetime]:
    """How far ahead a new/changed event is checked for overlaps."""
    if not event.weekdays:
        return event.start_at, event.end_at
    horizon = event.start_at + MAX_RECURRENCE_HORIZON
    if event.until is not None:
        until_end = datetime.combine(event.until + timedelta(days=2), datetime.min.time(), tzinfo=event.start_at.tzinfo)
        horizon = min(horizon, until_end)
    return event.start_at, horizon


def first_overlap(candidate: list[Occurrence], others: list[Occurrence]) -> tuple[Occurrence, Occurrence] | None:
    """First (candidate, other) pair whose intervals overlap; touching edges don't count."""
    others = sorted(others, key=lambda o: o.start_at)
    starts = [o.start_at for o in others]
    for c in candidate:
        # Others starting before c ends; scan back from there while they could still overlap.
        i = bisect_left(starts, c.end_at) - 1
        while i >= 0:
            o = others[i]
            if o.end_at > c.start_at:
                return c, o
            if o.start_at < c.start_at - timedelta(hours=24):  # events are ≤ 24 h long
                break
            i -= 1
    return None
