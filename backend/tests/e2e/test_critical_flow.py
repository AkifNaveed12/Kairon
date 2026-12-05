"""Phase 27 critical planning-loop E2E & synthetic load benchmark across scheduler, rescheduler & validation."""

import time
from datetime import UTC, datetime, timedelta
from datetime import time as dt_time
from uuid import uuid4
from zoneinfo import ZoneInfo

from app.modules.availability.domain import Rule, free_windows
from app.modules.calendar.domain import Occurrence
from app.modules.profile.preferences import PlanningPreferences
from app.modules.rescheduling.domain import BlockSnapshot, reconcile_placements
from app.modules.scheduling.engine.allocator import schedule
from app.modules.scheduling.engine.types import LockedBlock, PlanningContext, TaskCandidate
from app.modules.scheduling.engine.validator import validate_output


def test_critical_planning_loop_and_deadline_rebalance() -> None:
    tz = ZoneInfo("Asia/Karachi")
    first_day = datetime(2026, 12, 7, 8, 0, tzinfo=tz).date()
    last_day = first_day + timedelta(days=6)
    now = datetime(2026, 12, 7, 8, 0, tzinfo=tz).astimezone(UTC)
    window_start = now
    window_end = now + timedelta(days=7)

    # ISO weekdays 1..7, availability 08:00-18:00 local, fixed lecture weekdays 1..5 09:00-11:00 local.
    rules = [
        Rule(weekday=wd, start_time=dt_time(8, 0), end_time=dt_time(18, 0), kind="available") for wd in range(1, 8)
    ]
    fixed = [
        Occurrence(
            event_id=uuid4(),
            title="Algorithms Lecture",
            start_at=(datetime(2026, 12, 7 + wd, 9, 0, tzinfo=tz)).astimezone(UTC),
            end_at=(datetime(2026, 12, 7 + wd, 11, 0, tzinfo=tz)).astimezone(UTC),
            is_fixed=True,
            source="manual",
            recurring=True,
        )
        for wd in range(5)
    ]
    busy = [(o.start_at, o.end_at) for o in fixed]
    free = free_windows(rules, busy, tz, first_day, last_day)

    goal_id = uuid4()
    prereq_id = uuid4()
    followup_id = uuid4()
    tasks = [
        TaskCandidate(
            id=prereq_id,
            title="Implement graph search",
            goal_id=goal_id,
            goal_title="DSA Mastery",
            priority="normal",
            remaining_minutes=120,
            deadline=now + timedelta(days=5),
        ),
        TaskCandidate(
            id=followup_id,
            title="Solve DP problem set",
            goal_id=goal_id,
            goal_title="DSA Mastery",
            priority="normal",
            remaining_minutes=90,
            deadline=now + timedelta(days=6),
        ),
    ]

    ctx1 = PlanningContext(
        user_id=uuid4(),
        timezone=tz,
        window_start=window_start,
        window_end=window_end,
        now=now,
        free_windows=free,
        fixed_occurrences=fixed,
        locked_blocks=[],
        tasks=tasks,
        dependencies={followup_id: frozenset({prereq_id})},
        preferences=PlanningPreferences(day_mode="normal", preferred_session_minutes=60, break_minutes=15),
    )
    out1 = schedule(ctx1)
    validate_output(ctx1, out1)
    assert out1.unscheduled_minutes == 0
    assert len(out1.placements) >= 4

    # Simulate partial completion on prereq (-60m remaining) + an urgent new deadline tomorrow.
    urgent_id = uuid4()
    after_now = now + timedelta(days=1)
    after_day = after_now.astimezone(tz).date()
    locked = [
        b
        for b in [
            LockedBlock(
                id=uuid4(),
                task_id=prereq_id,
                start_at=out1.placements[0].start_at,
                end_at=out1.placements[0].end_at,
            )
        ]
        if b.end_at > after_now
    ]
    ctx2 = PlanningContext(
        user_id=ctx1.user_id,
        timezone=tz,
        window_start=after_now,
        window_end=window_end,
        now=after_now,
        free_windows=free_windows(rules, busy, tz, after_day, last_day),
        fixed_occurrences=fixed,
        locked_blocks=locked,
        tasks=[
            TaskCandidate(
                id=prereq_id,
                title="Implement graph search",
                goal_id=goal_id,
                goal_title="DSA Mastery",
                priority="normal",
                remaining_minutes=60,
                deadline=now + timedelta(days=5),
            ),
            tasks[1],
            TaskCandidate(
                id=urgent_id,
                title="Submit lab report",
                goal_id=goal_id,
                goal_title="DSA Mastery",
                priority="high",
                remaining_minutes=60,
                deadline=after_now + timedelta(hours=18),
            ),
        ],
        dependencies={followup_id: frozenset({prereq_id})},
        preferences=ctx1.preferences,
    )
    out2 = schedule(ctx2)
    validate_output(ctx2, out2)
    assert out2.unscheduled_minutes == 0
    urgent_blocks = [p for p in out2.placements if p.task_id == urgent_id]
    assert urgent_blocks and urgent_blocks[0].end_at <= after_now + timedelta(hours=18)

    prev_refs = [
        BlockSnapshot(
            id=uuid4(),
            task_id=p.task_id,
            title=p.title,
            start_at=p.start_at,
            end_at=p.end_at,
        )
        for p in out1.placements
        if p.start_at >= after_now
    ]
    reconciled = reconcile_placements(prev_refs, out2.placements, trigger_label="new urgent deadline", tz=tz)
    assert len(reconciled.created) + len(reconciled.updated) + len(reconciled.removed) >= 1


def test_synthetic_500_task_scheduler_benchmark_stays_under_budget() -> None:
    tz = ZoneInfo("UTC")
    first_day = datetime(2026, 12, 7, 6, 0, tzinfo=tz).date()
    last_day = first_day + timedelta(days=27)
    now = datetime(2026, 12, 7, 6, 0, tzinfo=tz)
    rules = [
        Rule(weekday=wd, start_time=dt_time(7, 0), end_time=dt_time(21, 0), kind="available") for wd in range(1, 8)
    ]
    window_end = now + timedelta(days=28)
    free = free_windows(rules, [], tz, first_day, last_day)

    tasks = [
        TaskCandidate(
            id=uuid4(),
            title=f"Synthetic Task {i}",
            goal_id=uuid4(),
            goal_title="Scale Benchmark",
            priority=("high" if i % 5 == 0 else "normal"),
            remaining_minutes=60,
            deadline=now + timedelta(days=(i % 25) + 2),
        )
        for i in range(500)
    ]
    ctx = PlanningContext(
        user_id=uuid4(),
        timezone=tz,
        window_start=now,
        window_end=window_end,
        now=now,
        free_windows=free,
        fixed_occurrences=[],
        locked_blocks=[],
        tasks=tasks,
        preferences=PlanningPreferences(day_mode="deep_work", preferred_session_minutes=60, break_minutes=10),
    )

    started = time.perf_counter()
    out = schedule(ctx)
    elapsed_ms = (time.perf_counter() - started) * 1000.0
    validate_output(ctx, out)
    assert len(out.placements) > 100
    assert elapsed_ms < 500.0, f"500-task schedule took {elapsed_ms:.1f}ms"
