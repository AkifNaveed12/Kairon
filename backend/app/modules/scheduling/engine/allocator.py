"""Free-slot allocator with task splitting, dependency ordering, soft preferences & warnings."""

import math
from collections import defaultdict
from collections.abc import Callable
from datetime import date, datetime, time, timedelta
from uuid import UUID
from zoneinfo import ZoneInfo

from app.modules.availability.domain import Interval, merge, subtract
from app.modules.personalization.domain import personalization_slot_bonus
from app.modules.profile.preferences import PlanningPreferences, waking_day
from app.modules.scheduling.engine.scoring import slot_suitability, task_score, window_preference_bonus
from app.modules.scheduling.engine.types import (
    PlannedPlacement,
    PlanningContext,
    ScheduleOutput,
    ScheduleWarning,
    TaskCandidate,
)
from app.shared.time import local_date, local_datetime

MIN_BLOCK_MINUTES = 25
MAX_BLOCK_MINUTES = 120
MIN_LEFTOVER_MINUTES = 15


def _split_local_midnights(intervals: list[Interval], tz: ZoneInfo) -> list[Interval]:
    """Ensure no open slot spans past local midnight so each block stays on one calendar day."""
    out: list[Interval] = []
    for start, end in intervals:
        cur = start
        while cur < end:
            next_day = local_datetime(cur.astimezone(tz).date() + timedelta(days=1), time.min, tz)
            chunk_end = min(end, next_day)
            if chunk_end > cur:
                out.append((cur, chunk_end))
            cur = chunk_end
    return out


def _open_slots(ctx: PlanningContext) -> list[Interval]:
    locked_intervals = merge((b.start_at, b.end_at) for b in ctx.locked_blocks)
    free = subtract(merge(ctx.free_windows), locked_intervals)
    clipped = [
        (max(s, ctx.window_start), min(e, ctx.window_end))
        for s, e in free
        if min(e, ctx.window_end) > max(s, ctx.window_start)
    ]
    return _split_local_midnights(merge(clipped), ctx.timezone)


def _minutes(start: datetime, end: datetime) -> int:
    return int((end - start).total_seconds() // 60)


def _best_slot(
    task: TaskCandidate,
    rem_minutes: int,
    earliest: datetime,
    slots: list[Interval],
    tz: ZoneInfo,
    prefs: PlanningPreferences,
    daily_minutes: dict[date, int],
    last_end_by_day: dict[date, datetime],
    *,
    p_enabled: bool = False,
    p_window: str | None = None,
    p_conf: str | None = None,
    prefer_room: bool = False,
) -> tuple[int, datetime, int] | None:
    """Pick `(slot_index, alloc_start, alloc_minutes)` balancing preferences, deadlines, and order."""
    needed_min = min(rem_minutes, MIN_BLOCK_MINUTES)
    target_max = max(MIN_BLOCK_MINUTES, min(MAX_BLOCK_MINUTES, prefs.preferred_session_minutes))
    best: tuple[float, int, datetime, int] | None = None
    for idx, (s, e) in enumerate(slots):
        raw_start = max(s, earliest)
        raw_mins = _minutes(raw_start, e)
        if raw_mins < needed_min:
            continue

        day = local_date(raw_start, tz)
        prev_end = last_end_by_day.get(day)
        has_break = True
        avail_start = raw_start
        if (
            prefs.break_minutes > 0
            and prev_end is not None
            and raw_start < prev_end + timedelta(minutes=prefs.break_minutes)
        ):
            padded = min(e, prev_end + timedelta(minutes=prefs.break_minutes))
            ideal_chunk = min(rem_minutes, target_max)
            if _minutes(padded, e) >= ideal_chunk:
                avail_start = padded
            else:
                has_break = False

        if prefer_room:  # not straight out of bed: start an hour after waking when the slot allows
            settled = local_datetime(waking_day(avail_start, prefs.sleep_end_obj, tz), prefs.sleep_end_obj, tz)
            settled += timedelta(hours=1)
            if avail_start < settled and _minutes(settled, e) >= min(rem_minutes, target_max):
                avail_start = settled
        avail_mins = _minutes(avail_start, e)
        if avail_mins < needed_min:
            continue
        alloc_mins = min(rem_minutes, avail_mins, target_max)
        # Avoid stranding a tiny sub-15m sliver when absorbing it fits cleanly within MAX_BLOCK_MINUTES.
        leftover = rem_minutes - alloc_mins
        if 0 < leftover < MIN_LEFTOVER_MINUTES and alloc_mins + leftover <= min(avail_mins, MAX_BLOCK_MINUTES):
            alloc_mins += leftover

        suit = (
            slot_suitability(task, avail_start, tz)
            + window_preference_bonus(
                avail_start,
                alloc_mins,
                tz,
                prefs,
                daily_minutes.get(day, 0),
                has_break_room=has_break,
                deadline=task.deadline,
            )
            + personalization_slot_bonus(
                avail_start,
                tz,
                enabled=p_enabled,
                preferred_window=p_window,
                window_confidence=p_conf,
            )
        )
        if prefer_room:  # a real stretch of free time (after classes, an evening) beats a sliver before the next class
            suit += min(_minutes(s, e), 240) / 12.0
        hours_offset = (avail_start - earliest).total_seconds() / 3600.0
        rank = (suit - hours_offset * 0.25, -idx)
        if best is None or rank > (best[0], best[1]):
            best = (suit - hours_offset * 0.25, -idx, avail_start, alloc_mins)
    if best is None:
        return None
    return (-best[1], best[2], best[3])


def _consume_slot(slots: list[Interval], idx: int, alloc_start: datetime, alloc_end: datetime) -> None:
    slot_start, slot_end = slots.pop(idx)
    after = (alloc_end, slot_end)
    before = (slot_start, alloc_start)
    additions = [iv for iv in (before, after) if _minutes(*iv) >= MIN_LEFTOVER_MINUTES]
    for offset, iv in enumerate(additions):
        slots.insert(idx + offset, iv)


def schedule(ctx: PlanningContext) -> ScheduleOutput:
    """Deterministically allocate tasks into free time slots respecting constraints & preferences."""
    slots = _open_slots(ctx)
    total_free_minutes = sum(_minutes(s, e) for s, e in slots)
    tasks_by_id = {t.id: t for t in ctx.tasks if t.remaining_minutes > 0}
    remaining = {tid: t.remaining_minutes for tid, t in tasks_by_id.items()}
    ordered_tasks = sorted(tasks_by_id.values(), key=lambda t: task_score(t, ctx.now))

    daily_minutes: dict[date, int] = defaultdict(int)
    last_end_by_day: dict[date, datetime] = {}
    for b in ctx.locked_blocks:
        if b.task_id is not None:
            b_day = local_date(b.start_at, ctx.timezone)
            daily_minutes[b_day] += max(0, _minutes(b.start_at, b.end_at))
            prev = last_end_by_day.get(b_day)
            last_end_by_day[b_day] = max(prev, b.end_at) if prev else b.end_at

    # Track when each task finished so dependents can only start strictly at/after prerequisite completion.
    task_last_end: dict[UUID, datetime] = {}
    placements: list[PlannedPlacement] = []

    def place(task: TaskCandidate, pool: list[Interval], idx: int, start: datetime, mins: int, reason: str) -> None:
        end = start + timedelta(minutes=mins)
        _consume_slot(pool, idx, start, end)
        remaining[task.id] -= mins
        day = local_date(start, ctx.timezone)
        daily_minutes[day] += mins
        last_end_by_day[day] = max(last_end_by_day.get(day, end), end)
        task_last_end[task.id] = max(task_last_end.get(task.id, end), end)
        placements.append(PlannedPlacement(task.id, task.title, start, end, reason))

    quota_goals = {q.goal_id for q in ctx.weekly_quotas}
    quota_warnings = _place_weekly_quotas(ctx, slots, ordered_tasks, remaining, daily_minutes, last_end_by_day, place)

    if total_free_minutes > 0 and ordered_tasks:
        made_progress = True
        while made_progress and slots:
            made_progress = False
            for task in ordered_tasks:
                rem = remaining[task.id]
                if rem <= 0 or task.goal_id in quota_goals:  # weekly-target goals are planned by their quota only
                    continue
                deps = ctx.dependencies.get(task.id, frozenset())
                unfinished_deps = [d for d in deps if d not in ctx.completed_task_ids and remaining.get(d, 0) > 0]
                if unfinished_deps:
                    continue
                earliest = max(
                    [ctx.window_start] + [task_last_end[d] for d in deps if d in task_last_end],
                )
                choice = _best_slot(
                    task,
                    rem,
                    earliest,
                    slots,
                    ctx.timezone,
                    ctx.preferences,
                    daily_minutes,
                    last_end_by_day,
                    p_enabled=ctx.personalization_enabled,
                    p_window=ctx.personalization_window,
                    p_conf=ctx.personalization_confidence,
                )
                if choice is None:
                    continue
                idx, alloc_start, alloc_mins = choice
                alloc_end = alloc_start + timedelta(minutes=alloc_mins)
                _consume_slot(slots, idx, alloc_start, alloc_end)
                remaining[task.id] -= alloc_mins
                p_day = local_date(alloc_start, ctx.timezone)
                daily_minutes[p_day] += alloc_mins
                prev_day_end = last_end_by_day.get(p_day)
                last_end_by_day[p_day] = max(prev_day_end, alloc_end) if prev_day_end else alloc_end
                prev_end = task_last_end.get(task.id)
                task_last_end[task.id] = max(prev_end, alloc_end) if prev_end else alloc_end
                reason = _build_reason(task, alloc_mins, alloc_start, ctx.timezone)
                placements.append(
                    PlannedPlacement(
                        task_id=task.id,
                        title=task.title,
                        start_at=alloc_start,
                        end_at=alloc_end,
                        explain_reason=reason,
                    )
                )
                made_progress = True
                break

    placements.sort(key=lambda p: (p.start_at, str(p.task_id)))
    # A weekly-target goal's work beyond this week's share is planned in later weeks, not "unscheduled".
    unscheduled = sum(m for tid, m in remaining.items() if tasks_by_id[tid].goal_id not in quota_goals)
    warnings = quota_warnings + _build_warnings(
        ctx, tasks_by_id, remaining, task_last_end, total_free_minutes, unscheduled, daily_minutes
    )
    return ScheduleOutput(placements=placements, unscheduled_minutes=unscheduled, warnings=warnings)


def _place_weekly_quotas(
    ctx: PlanningContext,
    slots: list[Interval],
    ordered_tasks: list[TaskCandidate],
    remaining: dict[UUID, int],
    daily_minutes: dict[date, int],
    last_end_by_day: dict[date, datetime],
    place: Callable[[TaskCandidate, list[Interval], int, datetime, int, str], None],
) -> list[ScheduleWarning]:
    """Plan each goal's weekly minutes evenly over the remaining days; shortfalls roll forward (weekends absorb them),
    then into the short after-bedtime overflow windows. This is how missed sessions are compensated in-week."""
    tz = ctx.timezone
    overflow = _split_local_midnights(merge(ctx.overflow_windows), tz)
    warnings: list[ScheduleWarning] = []

    def fill(goal_tasks: list[TaskCandidate], pool: list[Interval], lo: datetime, hi: datetime, cap: int) -> int:
        placed = 0
        while cap - placed >= MIN_LEFTOVER_MINUTES:
            task = next((t for t in goal_tasks if remaining[t.id] > 0), None)
            if task is None:
                break
            idxs = [i for i, (s, _) in enumerate(pool) if lo <= s < hi]
            choice = _best_slot(
                task,
                min(remaining[task.id], cap - placed),
                ctx.window_start,
                [pool[i] for i in idxs],
                tz,
                ctx.preferences,
                daily_minutes,
                last_end_by_day,
                prefer_room=True,
            )
            if choice is None:
                break
            sub_idx, start, mins = choice
            goal = f" for {task.goal_title}" if task.goal_title else ""
            reason = f"Weekly target{goal}: {mins}m at {start.astimezone(tz).strftime('%H:%M')}."
            place(task, pool, idxs[sub_idx], start, mins, reason)
            placed += mins
        return placed

    for q in sorted(ctx.weekly_quotas, key=lambda x: (x.start, str(x.goal_id))):
        goal_tasks = [t for t in ordered_tasks if t.goal_id == q.goal_id]
        # Spread over waking days (wake-up to wake-up), so 00:30 counts as the evening before, as people think of it.
        wake = ctx.preferences.sleep_end_obj
        lo = max(q.start, ctx.window_start)
        first, last = waking_day(lo, wake, tz), waking_day(q.end - timedelta(seconds=1), wake, tz)
        days = [first + timedelta(days=i) for i in range((last - first).days + 1)]
        left = q.minutes
        for i, day in enumerate(days):
            share = math.ceil(left / (len(days) - i))
            day_lo = max(lo, local_datetime(day, wake, tz))
            day_hi = min(q.end, local_datetime(day + timedelta(days=1), wake, tz))
            left -= fill(goal_tasks, slots, day_lo, day_hi, share)
        if left >= MIN_LEFTOVER_MINUTES:  # last day lost: any free time left this week, before touching sleep
            left -= fill(goal_tasks, slots, lo, q.end, left)
        if left >= MIN_LEFTOVER_MINUTES:
            left -= fill(goal_tasks, overflow, q.start, q.end, left)
        if left >= MIN_LEFTOVER_MINUTES:
            title = goal_tasks[0].goal_title if goal_tasks and goal_tasks[0].goal_title else "a goal"
            warnings.append(
                ScheduleWarning(
                    code="WEEKLY_TARGET_SHORT",
                    message=f"{left} minutes of {title}'s weekly target don't fit in this week's free time.",
                )
            )
    return warnings


def _build_reason(task: TaskCandidate, minutes: int, start_at: datetime, tz: ZoneInfo) -> str:
    local_time = start_at.astimezone(tz).strftime("%H:%M")
    goal = f" for {task.goal_title}" if task.goal_title else ""
    return f"Scheduled {minutes}m at {local_time}{goal} ({task.priority} priority)."


def _build_warnings(
    ctx: PlanningContext,
    tasks_by_id: dict[UUID, TaskCandidate],
    remaining: dict[UUID, int],
    task_last_end: dict[UUID, datetime],
    total_free_minutes: int,
    unscheduled_minutes: int,
    daily_minutes: dict[date, int],
) -> list[ScheduleWarning]:
    warnings: list[ScheduleWarning] = []
    if tasks_by_id and total_free_minutes == 0:
        warnings.append(
            ScheduleWarning(
                code="NO_AVAILABILITY",
                message="No free availability in this window after fixed commitments and sleep/blocked hours.",
            )
        )
        return warnings

    blocked = [
        tid
        for tid, rem in remaining.items()
        if rem > 0
        and any(d not in ctx.completed_task_ids and remaining.get(d, 0) > 0 for d in ctx.dependencies.get(tid, ()))
    ]
    if blocked:
        warnings.append(
            ScheduleWarning(
                code="BLOCKED_DEPENDENCY",
                message=f"{len(blocked)} task(s) wait on prerequisite tasks that did not complete in this window.",
            )
        )

    deadline_miss = any(
        (t.deadline is not None)
        and (
            (remaining[tid] > 0 and t.deadline <= ctx.window_end)
            or (tid in task_last_end and task_last_end[tid] > t.deadline)
        )
        for tid, t in tasks_by_id.items()
    )
    if deadline_miss:
        warnings.append(
            ScheduleWarning(
                code="DEADLINE_OVERLOAD",
                message="Some work could not fit before its deadline in the available time.",
            )
        )
    elif unscheduled_minutes > 0:
        warnings.append(
            ScheduleWarning(
                code="OVERLOAD",
                message=f"{unscheduled_minutes} minutes of remaining work did not fit inside this planning window.",
            )
        )

    budget = ctx.preferences.active_day_budget_minutes
    overloaded_days = [(d, mins) for d, mins in sorted(daily_minutes.items()) if mins > budget]
    if overloaded_days:
        mode_label = ctx.preferences.day_mode.replace("_", " ")
        labels = ", ".join(f"{d.strftime('%a %b %d')} ({m}m)" for d, m in overloaded_days[:3])
        warnings.append(
            ScheduleWarning(
                code="DAY_OVERLOAD",
                message=f"{len(overloaded_days)} day(s) exceed your {budget}m {mode_label} daily target: {labels}.",
            )
        )
    return warnings
