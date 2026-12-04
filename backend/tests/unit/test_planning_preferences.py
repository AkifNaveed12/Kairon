"""Unit tests for Phase 10 planning preferences validation, soft scoring & overload reporting."""

from datetime import UTC, date, datetime, time, timedelta
from uuid import uuid4
from zoneinfo import ZoneInfo

from app.modules.availability.domain import Rule, free_windows
from app.modules.profile.preferences import PlanningPreferences, sleep_rules_for_preferences, validate_preferences
from app.modules.scheduling.engine.allocator import schedule
from app.modules.scheduling.engine.types import PlanningContext, TaskCandidate, context_hash
from app.modules.scheduling.engine.validator import validate_output
from app.shared.time import local_datetime


def _ctx_with_prefs(
    tasks: list[TaskCandidate],
    prefs: PlanningPreferences,
    *,
    rules: list[Rule] | None = None,
    days_count: int = 3,
    tz_name: str = "UTC",
) -> PlanningContext:
    tz = ZoneInfo(tz_name)
    first = date(2026, 12, 7)
    w_start = local_datetime(first, time.min, tz)
    w_end = local_datetime(first + timedelta(days=days_count), time.min, tz)
    windows = free_windows(
        rules or [Rule(d, time(9, 0), time(21, 0), "available") for d in range(1, 8)],
        [],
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
        fixed_occurrences=[],
        locked_blocks=[],
        tasks=tasks,
        preferences=prefs,
    )


def test_defaults_and_conflicting_preferences_validation() -> None:
    defaults = PlanningPreferences.from_raw(None)
    assert defaults.day_mode == "normal"
    assert defaults.active_day_budget_minutes == 180
    assert validate_preferences(defaults) == {}

    # Inverted day-length ordering fails cleanly.
    inverted = PlanningPreferences(minimum_day_minutes=200, normal_day_minutes=120)
    assert "minimum_day_minutes" in validate_preferences(inverted)

    inverted_deep = PlanningPreferences(normal_day_minutes=350, deep_work_day_minutes=300)
    assert "deep_work_day_minutes" in validate_preferences(inverted_deep)

    # Sleep equals or out-of-bounds duration (<4h or >14h) rejected.
    same_sleep = PlanningPreferences(sleep_start="23:00", sleep_end="23:00")
    assert "sleep_end" in validate_preferences(same_sleep)
    short_sleep = PlanningPreferences(sleep_start="01:00", sleep_end="03:00")
    assert "sleep_end" in validate_preferences(short_sleep)
    long_sleep = PlanningPreferences(sleep_start="18:00", sleep_end="10:00")
    assert "sleep_end" in validate_preferences(long_sleep)

    # Latest work cutoff strictly inside sleep fails; equal to sleep_start is valid.
    bad_cutoff = PlanningPreferences(sleep_start="22:00", sleep_end="06:00", latest_work_time="23:30")
    assert "latest_work_time" in validate_preferences(bad_cutoff)
    edge_cutoff = PlanningPreferences(sleep_start="22:00", sleep_end="06:00", latest_work_time="22:00")
    assert validate_preferences(edge_cutoff) == {}


def test_minimum_mode_paces_across_days_and_respects_preferred_session_and_breaks() -> None:
    prefs = PlanningPreferences(
        day_mode="minimum",
        minimum_day_minutes=60,
        preferred_session_minutes=45,
        break_minutes=15,
        latest_work_time="19:00",
    )
    t1 = TaskCandidate(uuid4(), "Task One", uuid4(), "Goal", "high", 90)
    t2 = TaskCandidate(uuid4(), "Task Two", uuid4(), "Goal", "normal", 60)

    # Two days, 4h open per day: preferred 45m sessions & 60m minimum-day cap spreads work calmly across days.
    ctx = _ctx_with_prefs(
        [t1, t2],
        prefs,
        rules=[Rule(d, time(17, 0), time(21, 0), "available") for d in range(1, 8)],
        days_count=4,
    )
    out1 = schedule(ctx)
    out2 = schedule(ctx)
    assert out1 == out2
    validate_output(ctx, out1)
    assert out1.unscheduled_minutes == 0

    # Preferred 45m split produces 45m chunks on the 90m task and stays under 60m/day target on Day 1.
    t1_durations = [int((p.end_at - p.start_at).total_seconds() // 60) for p in out1.placements if p.task_id == t1.id]
    assert t1_durations == [45, 45]
    by_day: dict[date, list[tuple[datetime, datetime]]] = {}
    for p in out1.placements:
        by_day.setdefault(p.start_at.date(), []).append((p.start_at, p.end_at))
    # Day 1 receives <= 60m and blocks stop before 19:00 cutoff.
    assert sum(int((e - s).total_seconds() // 60) for s, e in by_day[date(2026, 12, 7)]) <= 60
    assert all(p.end_at.hour <= 19 for p in out1.placements)

    # Context hash changes when preferences change.
    other_ctx = _ctx_with_prefs(
        [t1, t2],
        PlanningPreferences(day_mode="deep_work", deep_work_day_minutes=300),
        rules=[Rule(d, time(17, 0), time(21, 0), "available") for d in range(1, 8)],
        days_count=4,
    )
    assert context_hash(ctx) != context_hash(other_ctx)


def test_soft_overload_reporting_and_sleep_rules() -> None:
    # Single day with 180m task due today & minimum=60m budget: soft cap allows urgent finish and reports DAY_OVERLOAD.
    prefs = PlanningPreferences(
        day_mode="minimum", minimum_day_minutes=60, preferred_session_minutes=60, break_minutes=15
    )
    t_urgent = TaskCandidate(
        uuid4(),
        "Cram",
        uuid4(),
        "Goal",
        "high",
        180,
        deadline=datetime(2026, 12, 7, 17, 0, tzinfo=UTC),
    )
    ctx = _ctx_with_prefs(
        [t_urgent],
        prefs,
        rules=[Rule(1, time(9, 0), time(16, 0), "available")],
        days_count=1,
    )
    out = schedule(ctx)
    validate_output(ctx, out)
    assert out.unscheduled_minutes == 0
    assert any(w.code == "DAY_OVERLOAD" for w in out.warnings)

    # Break preference adds 15m gap between consecutive sessions on the same day when room allows.
    sorted_p = sorted(out.placements, key=lambda p: p.start_at)
    assert (sorted_p[1].start_at - sorted_p[0].end_at) >= timedelta(minutes=15)

    # Sleep rules generator produces 7 weekday overnight intervals.
    sleep_rules = sleep_rules_for_preferences(prefs)
    assert len(sleep_rules) == 7 and all(r.kind == "sleep" for r in sleep_rules)
