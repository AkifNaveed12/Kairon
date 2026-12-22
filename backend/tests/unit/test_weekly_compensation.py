"""The core Kairon promise on a real week (BSE-5B timetable, Asia/Karachi).

The student commits 10 h/week to FastAPI. Classes, dinner (20:00-20:30) and the parents call (20:30-21:00) are fixed;
sleep is 01:00-07:30. Kairon spreads the 10 h over the week; when days are missed or lost, it moves the shortfall into
the free time left in the same week (weekends absorb most), and only as a last resort up to 1 h past bedtime.
"""

import uuid
from datetime import UTC, date, datetime, time, timedelta
from zoneinfo import ZoneInfo

from app.modules.availability.domain import Rule, free_windows
from app.modules.calendar.domain import Occurrence
from app.modules.profile.preferences import PlanningPreferences, sleep_rules_for_preferences
from app.modules.scheduling.engine.allocator import schedule
from app.modules.scheduling.engine.types import PlannedPlacement, PlanningContext, TaskCandidate, WeeklyQuota
from app.shared.time import local_date, local_datetime

TZ = ZoneInfo("Asia/Karachi")
MONDAY = date(2026, 12, 14)
GOAL = uuid.uuid4()
TASK = uuid.uuid4()

# (weekday 0=Mon, start, end) from timetable_BSE-5B.png
CLASSES = [
    (0, "08:30", "11:30"), (0, "13:30", "16:30"),
    (1, "11:00", "13:00"), (1, "13:30", "16:30"),
    (2, "09:30", "11:00"), (2, "11:00", "13:00"),
    (3, "08:30", "10:00"), (3, "10:00", "11:30"), (3, "13:30", "16:30"),
    (4, "09:30", "11:30"), (4, "11:30", "13:00"), (4, "14:30", "16:30"),
]  # fmt: skip
ROUTINES = [("20:00", "20:30"), ("20:30", "21:00")]  # dinner, call with parents (every day)


def _at(day: date, hhmm: str) -> datetime:
    return local_datetime(day, time.fromisoformat(hhmm), TZ)


def _occ(day: date, start: str, end: str, title: str = "fixed") -> Occurrence:
    return Occurrence(None, title, _at(day, start), _at(day, end), True, "manual", True)


def _week_fixed(extra: list[Occurrence] | None = None) -> list[Occurrence]:
    days = [MONDAY + timedelta(days=i) for i in range(7)]
    occ = [_occ(MONDAY + timedelta(days=wd), s, e) for wd, s, e in CLASSES]
    occ += [_occ(d, s, e) for d in days for s, e in ROUTINES]
    return occ + (extra or [])


def _ctx(now: datetime, minutes: int, *, delay: int = 60, extra: list[Occurrence] | None = None) -> PlanningContext:
    prefs = PlanningPreferences(sleep_start="01:00", sleep_end="07:30", max_sleep_delay_minutes=delay)
    fixed = _week_fixed(extra)
    rules: list[Rule] = sleep_rules_for_preferences(prefs)
    window_end = _at(MONDAY + timedelta(days=7), "00:00")
    free = free_windows(rules, [(o.start_at, o.end_at) for o in fixed], TZ, local_date(now, TZ), MONDAY + timedelta(6))
    overflow = []
    if delay:
        for i in range(8):
            s = _at(MONDAY + timedelta(days=i), "01:00")
            overflow.append((s, s + timedelta(minutes=delay)))
    overflow = [(max(s, now), e) for s, e in overflow if e > now and s < window_end]
    task = TaskCandidate(TASK, "Campus X FastAPI playlist", GOAL, "Learn FastAPI", "normal", 10000)
    return PlanningContext(
        user_id=uuid.uuid4(),
        timezone=TZ,
        window_start=now,
        window_end=window_end,
        now=now,
        free_windows=free,
        fixed_occurrences=fixed,
        locked_blocks=[],
        tasks=[task],
        preferences=prefs,
        weekly_quotas=[WeeklyQuota(GOAL, now, window_end, minutes)],
        overflow_windows=overflow,
    )


def _per_day(placements: list[PlannedPlacement]) -> dict[date, int]:
    out: dict[date, int] = {}
    for p in placements:
        d = local_date(p.start_at, TZ)
        out[d] = out.get(d, 0) + int((p.end_at - p.start_at).total_seconds() // 60)
    return out


def _assert_no_clash(placements: list[PlannedPlacement], fixed: list[Occurrence]) -> None:
    for p in placements:
        assert all(p.end_at <= o.start_at or p.start_at >= o.end_at for o in fixed), p
        assert not (time(2, 0) <= p.start_at.astimezone(TZ).time() < time(7, 30)), p  # never past the extension


def test_ten_hours_spread_over_the_whole_week() -> None:
    now = _at(MONDAY, "07:30")
    ctx = _ctx(now, 600)
    out = schedule(ctx)
    per_day = _per_day(out.placements)
    assert sum(per_day.values()) == 600
    assert len(per_day) == 7 and max(per_day.values()) - min(per_day.values()) <= 30  # even daily share
    assert not out.warnings
    _assert_no_clash(out.placements, ctx.fixed_occurrences)


def test_missed_monday_and_tuesday_are_compensated_in_the_same_week() -> None:
    # Wednesday morning: nothing was done Mon/Tue, so all 600 minutes are still left (that's what the service passes).
    now = _at(MONDAY + timedelta(days=2), "07:30")
    out = schedule(_ctx(now, 600))
    per_day = _per_day(out.placements)
    assert sum(per_day.values()) == 600
    assert min(per_day) == MONDAY + timedelta(days=2)  # only Wed-Sun
    assert len(per_day) == 5 and all(m >= 110 for m in per_day.values())
    assert not out.warnings


def test_lost_evenings_shift_load_to_the_weekend() -> None:
    # A gathering/emergency takes Wed-Fri evenings and the gaps between classes; the weekend picks up the slack.
    now = _at(MONDAY + timedelta(days=2), "07:30")
    extra = [_occ(MONDAY + timedelta(days=i), "07:30", "20:00", "busy day") for i in (2, 3, 4)] + [
        _occ(MONDAY + timedelta(days=i), "21:00", "23:59", "gathering") for i in (2, 3, 4)
    ]
    ctx = _ctx(now, 600, extra=extra)
    out = schedule(ctx)
    per_day = _per_day(out.placements)
    sat, sun = MONDAY + timedelta(days=5), MONDAY + timedelta(days=6)
    assert sum(per_day.values()) == 600
    assert per_day[sat] + per_day[sun] >= 480
    _assert_no_clash(out.placements, ctx.fixed_occurrences)


def test_bedtime_extension_is_the_last_resort() -> None:
    sat, sun = MONDAY + timedelta(days=5), MONDAY + timedelta(days=6)
    sunday_out = [_occ(sun, "07:30", "23:59", "trip")]  # Sunday is lost, so Saturday night is all that's left
    # Saturday 22:00 with 90 minutes owed: 22:00-01:00 holds them, no extension needed.
    out = schedule(_ctx(_at(sat, "22:00"), 90, extra=sunday_out))
    assert sum(_per_day(out.placements).values()) == 90
    assert all(p.end_at <= _at(sun, "01:00") for p in out.placements)
    # Saturday 23:45 with 120 owed: only 75 minutes before 01:00, so up to an hour past bedtime is used.
    out = schedule(_ctx(_at(sat, "23:45"), 120, extra=sunday_out))
    assert sum(_per_day(out.placements).values()) >= 105
    assert any(p.end_at > _at(sun, "01:00") for p in out.placements)
    assert all(p.end_at <= _at(sun, "02:00") for p in out.placements)
    assert not any(w.code == "WEEKLY_TARGET_SHORT" for w in out.warnings)
    # Without the allowance Kairon reports the shortfall instead of eating more sleep.
    out = schedule(_ctx(_at(sat, "23:45"), 120, delay=0, extra=sunday_out))
    assert any(w.code == "WEEKLY_TARGET_SHORT" for w in out.warnings)


def test_quota_goal_tasks_are_not_planned_beyond_the_target() -> None:
    ctx = _ctx(_at(MONDAY, "07:30"), 120)
    out = schedule(ctx)
    assert sum(_per_day(out.placements).values()) == 120  # a 10000-minute task still gets only the week's share


def test_now_is_utc_aware() -> None:
    assert _at(MONDAY, "07:30").tzinfo is not None and _at(MONDAY, "07:30").astimezone(UTC).hour == 2
