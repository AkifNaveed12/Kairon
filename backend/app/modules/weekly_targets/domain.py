"""Week boundaries (planning.md §21): weeks start on Monday in the user's timezone."""

from datetime import UTC, date, datetime, time, timedelta
from zoneinfo import ZoneInfo

from app.shared.time import local_datetime


def monday(day: date) -> date:
    return day - timedelta(days=day.weekday())


def current_week(tz: ZoneInfo, now: datetime | None = None) -> date:
    return monday((now or datetime.now(UTC)).astimezone(tz).date())


def week_bounds(week_start: date, tz: ZoneInfo) -> tuple[datetime, datetime]:
    """[Monday 00:00, next Monday 00:00) local, as UTC instants (167 or 169 hours across DST)."""
    return local_datetime(week_start, time.min, tz), local_datetime(week_start + timedelta(days=7), time.min, tz)


def percent(done: int, target: int) -> int:
    return min(100, round(done * 100 / target))
