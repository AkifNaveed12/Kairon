"""Focus session timing rules (planning.md §22: elapsed derived from server timestamps)."""

from datetime import datetime


def elapsed_seconds(
    started_at: datetime,
    paused_total_seconds: int,
    paused_at: datetime | None,
    now: datetime,
) -> int:
    end_at = paused_at if paused_at is not None else now
    raw = round((end_at - started_at).total_seconds()) - paused_total_seconds
    return max(0, raw)


def elapsed_minutes(
    started_at: datetime,
    paused_total_seconds: int,
    paused_at: datetime | None,
    now: datetime,
) -> int:
    return round(elapsed_seconds(started_at, paused_total_seconds, paused_at, now) / 60)


def pause_duration_seconds(paused_at: datetime, now: datetime) -> int:
    return max(0, round((now - paused_at).total_seconds()))
