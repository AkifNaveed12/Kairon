"""Pure timezone-aware daily analytics aggregation & trend math (no DB/IO)."""

from dataclasses import dataclass
from datetime import date, datetime, timedelta
from zoneinfo import ZoneInfo

from app.shared.time import local_date

MAX_ANALYTICS_DAYS = 90


@dataclass(frozen=True)
class BlockFact:
    start_at: datetime
    end_at: datetime
    status: str  # planned | completed | partial | missed | skipped | cancelled


@dataclass(frozen=True)
class ProgressFact:
    recorded_at: datetime
    actual_minutes: int
    status: str


@dataclass(frozen=True)
class DailyBucket:
    metric_date: date
    planned_minutes: int = 0
    actual_minutes: int = 0
    available_minutes: int = 0
    completed_sessions: int = 0
    missed_sessions: int = 0
    rescheduled_sessions: int = 0


def safe_rate(numerator: int | float, denominator: int | float) -> float:
    if denominator <= 0:
        return 0.0
    return round(max(0.0, min(1.0, float(numerator) / float(denominator))), 3)


def trend_delta_percent(current: int | float, previous: int | float) -> float | None:
    """Returns percent delta vs previous period, or None when baseline is zero (`doc 17 §21`)."""
    if previous <= 0:
        return None
    return round(((float(current) - float(previous)) / float(previous)) * 100.0, 1)


def build_daily_buckets(
    start_date: date,
    end_date: date,
    tz: ZoneInfo,
    *,
    blocks: list[BlockFact],
    progress: list[ProgressFact],
    rescheduled_at: list[datetime],
    available_by_day: dict[date, int],
) -> list[DailyBucket]:
    """Bucket execution records cleanly by user's local calendar date (`doc 17 §20`)."""
    if end_date < start_date:
        return []
    days = [start_date + timedelta(days=i) for i in range((end_date - start_date).days + 1)]
    planned: dict[date, int] = {d: 0 for d in days}
    actual: dict[date, int] = {d: 0 for d in days}
    completed: dict[date, int] = {d: 0 for d in days}
    missed: dict[date, int] = {d: 0 for d in days}
    rescheduled: dict[date, int] = {d: 0 for d in days}

    for blk in blocks:
        if blk.status == "cancelled":
            continue
        day = local_date(blk.start_at, tz)
        if day not in planned:
            continue
        mins = max(0, int((blk.end_at - blk.start_at).total_seconds() // 60))
        planned[day] += mins
        if blk.status == "completed":
            completed[day] += 1
        elif blk.status in {"missed", "skipped"}:
            missed[day] += 1

    for pr in progress:
        day = local_date(pr.recorded_at, tz)
        if day not in actual:
            continue
        actual[day] += max(0, pr.actual_minutes)

    for dt in rescheduled_at:
        day = local_date(dt, tz)
        if day in rescheduled:
            rescheduled[day] += 1

    return [
        DailyBucket(
            metric_date=d,
            planned_minutes=planned[d],
            actual_minutes=actual[d],
            available_minutes=max(0, available_by_day.get(d, 0)),
            completed_sessions=completed[d],
            missed_sessions=missed[d],
            rescheduled_sessions=rescheduled[d],
        )
        for d in days
    ]
