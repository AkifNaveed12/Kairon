from datetime import UTC, date, datetime, time, timedelta
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest

from app.core.errors import AppError
from app.modules.availability.domain import Rule, free_windows
from app.modules.calendar.domain import Occurrence
from app.modules.jobs.domain import backoff_seconds
from app.modules.scheduling.engine.allocator import schedule
from app.modules.scheduling.engine.types import (
    LockedBlock,
    PlannedPlacement,
    PlanningContext,
    ScheduleOutput,
    TaskCandidate,
    context_hash,
)
from app.modules.scheduling.engine.validator import validate_output
from app.shared.time import local_datetime


def _task(
    title: str,
    minutes: int,
    *,
    priority: str = "normal",
    deadline: datetime | None = None,
    preferred_time: str | None = None,
) -> TaskCandidate:
    return TaskCandidate(
        id=uuid4(),
        title=title,
        goal_id=uuid4(),
        goal_title="Goal",
        priority=priority,
        remaining_minutes=minutes,
        deadline=deadline,
        preferred_time=preferred_time,
    )


def _ctx(
    tasks: list[TaskCandidate],
    *,
    rules: list[Rule] | None = None,
    busy: list[Occurrence] | None = None,
    locked: list[LockedBlock] | None = None,
    deps: dict | None = None,  # type: ignore[type-arg]
    tz_name: str = "UTC",
    first: date = date(2026, 12, 7),
    days_count: int = 3,
) -> PlanningContext:
    tz = ZoneInfo(tz_name)
    w_start = local_datetime(first, time.min, tz)
    w_end = local_datetime(first + timedelta(days=days_count), time.min, tz)
    fixed = busy or []
    windows = free_windows(
        rules or [Rule(d, time(9, 0), time(12, 0), "available") for d in range(1, 8)],
        [(o.start_at, o.end_at) for o in fixed],
        tz,
        first,
        first + timedelta(days=days_count - 1),
    )
    return PlanningContext(
        user_id=uuid4(),
        timezone=tz,
        window_start=w_start,
        window_end=w_end,
        now=w_start,
        free_windows=windows,
        fixed_occurrences=fixed,
        locked_blocks=locked or [],
        tasks=tasks,
        dependencies=deps or {},
    )


def test_determinism_priority_deadlines_and_splitting() -> None:
    low = _task("Low long", 180, priority="low")
    high = _task("High urgent", 60, priority="high", deadline=datetime(2026, 12, 7, 18, 0, tzinfo=UTC))
    busy = [
        Occurrence(
            uuid4(),
            "Class",
            datetime(2026, 12, 7, 9, 0, tzinfo=UTC),
            datetime(2026, 12, 7, 10, 0, tzinfo=UTC),
            True,
            "manual",
            False,
        )
    ]
    ctx = _ctx([low, high], busy=busy)
    out1 = schedule(ctx)
    out2 = schedule(ctx)
    assert out1 == out2 and len(context_hash(ctx)) == 64
    validate_output(ctx, out1)

    # High urgent schedules before Low long, and Low (180m) splits cleanly across remaining <=90m blocks.
    assert out1.placements[0].task_id == high.id
    assert out1.placements[0].start_at >= datetime(2026, 12, 7, 10, 0, tzinfo=UTC)
    assert out1.unscheduled_minutes == 0
    low_blocks = [p for p in out1.placements if p.task_id == low.id]
    assert sum(int((p.end_at - p.start_at).total_seconds() // 60) for p in low_blocks) == 180
    assert all(int((p.end_at - p.start_at).total_seconds() // 60) <= 90 for p in low_blocks)


def test_dependencies_and_locked_blocks_preserved() -> None:
    t1 = _task("Prereq", 60)
    t2 = _task("Dependent", 60, priority="high")
    locked = [
        LockedBlock(uuid4(), None, datetime(2026, 12, 7, 9, 0, tzinfo=UTC), datetime(2026, 12, 7, 10, 0, tzinfo=UTC))
    ]
    ctx = _ctx([t1, t2], locked=locked, deps={t2.id: frozenset({t1.id})}, days_count=1)
    out = schedule(ctx)
    validate_output(ctx, out)
    p1 = [p for p in out.placements if p.task_id == t1.id][0]
    p2 = [p for p in out.placements if p.task_id == t2.id][0]
    assert p1.start_at >= datetime(2026, 12, 7, 10, 0, tzinfo=UTC)
    assert p2.start_at >= p1.end_at


def test_empty_availability_and_overload_warnings() -> None:
    task = _task("Heavy", 120, deadline=datetime(2026, 12, 7, 11, 0, tzinfo=UTC))
    no_free = _ctx([task], rules=[Rule(d, time(0, 0), time(0, 0), "blocked") for d in range(1, 8)], days_count=1)
    empty_out = schedule(no_free)
    assert empty_out.placements == [] and empty_out.unscheduled_minutes == 120
    assert [w.code for w in empty_out.warnings] == ["NO_AVAILABILITY"]

    overloaded = _ctx(
        [_task("Way too much", 600, deadline=datetime(2026, 12, 7, 12, 0, tzinfo=UTC))],
        rules=[Rule(1, time(9, 0), time(10, 0), "available")],
        days_count=1,
    )
    over_out = schedule(overloaded)
    validate_output(overloaded, over_out)
    assert over_out.unscheduled_minutes == 540
    assert any(w.code == "DEADLINE_OVERLOAD" for w in over_out.warnings)


def test_midnight_split_and_dst_window() -> None:
    tz = ZoneInfo("America/New_York")
    # 2026-11-01 is fall-back DST day; overnight open availability splits cleanly at local midnight.
    first = date(2026, 11, 1)
    t = _task("Late study", 90)
    ctx = _ctx(
        [t],
        rules=[Rule(7, time(23, 0), time(2, 0), "available")],
        tz_name="America/New_York",
        first=first,
        days_count=2,
    )
    out = schedule(ctx)
    validate_output(ctx, out)
    for p in out.placements:
        assert p.start_at.astimezone(tz).date() == (p.end_at - timedelta(microseconds=1)).astimezone(tz).date()


def test_validator_catches_invariant_violations_and_backoff() -> None:
    t = _task("T", 60)
    ctx = _ctx([t], days_count=1)
    bad = ScheduleOutput(
        placements=[
            PlannedPlacement(t.id, t.title, ctx.window_start, ctx.window_start + timedelta(minutes=90), "too long")
        ],
        unscheduled_minutes=0,
        warnings=[],
    )
    with pytest.raises(AppError) as exc:
        validate_output(ctx, bad)
    assert exc.value.code == "SCHEDULER_VALIDATION_FAILED"
    assert [backoff_seconds(i) for i in (1, 2, 3, 20)] == [15, 30, 60, 900]
