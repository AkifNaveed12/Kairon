"""The one place that turns user-local wall-clock time into UTC instants (B10). Business logic stays out."""

from collections.abc import Iterator
from datetime import UTC, date, datetime, time, timedelta
from zoneinfo import ZoneInfo


def local_datetime(day: date, at: time, tz: ZoneInfo) -> datetime:
    """Wall-clock time on a local day → aware UTC instant. A time skipped by DST resolves forward (fold=0)."""
    return datetime.combine(day, at, tzinfo=tz).astimezone(UTC)


def local_date(instant: datetime, tz: ZoneInfo) -> date:
    return instant.astimezone(tz).date()


def days(start: date, end: date) -> Iterator[date]:
    """Every date from start to end inclusive."""
    for offset in range((end - start).days + 1):
        yield start + timedelta(days=offset)


def local_day_bounds(day: date, tz: ZoneInfo) -> tuple[datetime, datetime]:
    """[start, end) of a local day as UTC instants — 23 or 25 hours long on DST change days."""
    return local_datetime(day, time.min, tz), local_datetime(day + timedelta(days=1), time.min, tz)
