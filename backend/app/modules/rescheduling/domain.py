"""Pure dynamic rescheduling domain logic: selective horizon & schedule diffing (no DB/IO)."""

from collections import defaultdict
from collections.abc import Iterable
from dataclasses import dataclass
from datetime import datetime, time, timedelta
from uuid import UUID
from zoneinfo import ZoneInfo

from app.modules.scheduling.engine.types import PlannedPlacement
from app.shared.time import local_date, local_datetime

MAX_HORIZON = timedelta(days=31)


@dataclass(frozen=True)
class BlockSnapshot:
    id: UUID
    task_id: UUID | None
    title: str
    start_at: datetime
    end_at: datetime


@dataclass(frozen=True)
class ChangeDraft:
    action: str  # created | moved | resized | removed | kept_locked | completed | missed | partially_completed
    task_id: UUID | None
    reason: str
    before_start_at: datetime | None = None
    before_end_at: datetime | None = None
    after_start_at: datetime | None = None
    after_end_at: datetime | None = None
    block_id: UUID | None = None


@dataclass(frozen=True)
class ReconcileResult:
    unchanged: list[tuple[BlockSnapshot, PlannedPlacement]]
    updated: list[tuple[BlockSnapshot, PlannedPlacement, ChangeDraft]]
    created: list[PlannedPlacement]
    removed: list[tuple[BlockSnapshot, ChangeDraft]]


def round_up_5m(dt: datetime) -> datetime:
    rem = (5 - (dt.minute % 5)) % 5
    return dt.replace(second=0, microsecond=0) + timedelta(minutes=rem)


def compute_affected_horizon(
    reason: str,
    tz: ZoneInfo,
    now: datetime,
    *,
    requested_start: datetime | None = None,
    requested_end: datetime | None = None,
    pivot_at: datetime | None = None,
    min_start: datetime | None = None,
    min_end: datetime | None = None,
    deadlines: Iterable[datetime | None] = (),
) -> tuple[datetime, datetime]:
    """Compute the smallest future `[window_start, window_end)` affected by a trigger."""
    floor_start = round_up_5m(now)

    if requested_start is not None:
        window_start = max(floor_start, requested_start)
    elif reason in {"missed_session", "progress_changed"} and pivot_at is not None:
        window_start = max(floor_start, pivot_at)
    elif reason == "calendar_changed" and pivot_at is not None and pivot_at > floor_start:
        pivot_day = local_datetime(local_date(pivot_at, tz), time.min, tz)
        window_start = max(floor_start, pivot_day)
    else:
        window_start = floor_start

    if requested_start is None and min_start is not None and min_start > window_start:
        window_start = min_start

    max_allowed_end = window_start + MAX_HORIZON
    if requested_end is not None:
        window_end = min(requested_end, max_allowed_end)
        if window_end <= window_start:
            window_end = min(window_start + timedelta(days=7), max_allowed_end)
        return window_start, window_end

    default_end = local_datetime(local_date(window_start, tz) + timedelta(days=7), time.min, tz)
    candidate_ends = [default_end]
    if min_end is not None and min_end > window_start:
        candidate_ends.append(min_end)
    for dl in deadlines:
        if dl is not None and dl > window_start:
            candidate_ends.append(local_datetime(local_date(dl, tz) + timedelta(days=1), time.min, tz))
    window_end = min(max(candidate_ends), max_allowed_end)
    return window_start, window_end


def _fmt_slot(dt: datetime, tz: ZoneInfo) -> str:
    return dt.astimezone(tz).strftime("%a %H:%M")


def _duration_minutes(start: datetime, end: datetime) -> int:
    return max(1, int((end - start).total_seconds() // 60))


def format_change_reason(
    action: str,
    title: str,
    *,
    before_start: datetime | None = None,
    before_end: datetime | None = None,
    after_start: datetime | None = None,
    after_end: datetime | None = None,
    trigger_label: str = "schedule update",
    tz: ZoneInfo,
    actual_minutes: int | None = None,
) -> str:
    if action == "moved" and before_start and after_start:
        text = f"Moved '{title}' from {_fmt_slot(before_start, tz)} to {_fmt_slot(after_start, tz)} ({trigger_label})."
    elif action == "resized" and after_start and after_end:
        mins = _duration_minutes(after_start, after_end)
        text = f"Adjusted '{title}' to {mins}m at {_fmt_slot(after_start, tz)} ({trigger_label})."
    elif action == "created" and after_start and after_end:
        mins = _duration_minutes(after_start, after_end)
        text = f"Scheduled '{title}' ({mins}m) at {_fmt_slot(after_start, tz)} ({trigger_label})."
    elif action == "removed" and before_start:
        text = f"Cleared '{title}' from {_fmt_slot(before_start, tz)} ({trigger_label})."
    elif action == "completed":
        mins = actual_minutes or 0
        text = f"Completed {mins}m session on '{title}'."
    elif action == "missed" and before_start:
        text = f"Missed '{title}' at {_fmt_slot(before_start, tz)}; remaining work replanned."
    elif action == "partially_completed":
        mins = actual_minutes or 0
        text = f"Logged {mins}m on '{title}'; remaining effort redistributed."
    else:
        text = f"Updated '{title}' ({trigger_label})."
    return text[:500]


def reconcile_placements(
    old_unlocked: list[BlockSnapshot],
    placements: list[PlannedPlacement],
    *,
    trigger_label: str,
    tz: ZoneInfo,
) -> ReconcileResult:
    """Diff existing unlocked planned blocks against new placements preserving unchanged/moved identities."""
    old_by_task: dict[UUID | None, list[BlockSnapshot]] = defaultdict(list)
    for b in sorted(old_unlocked, key=lambda item: (item.start_at, str(item.id))):
        old_by_task[b.task_id].append(b)

    new_by_task: dict[UUID | None, list[PlannedPlacement]] = defaultdict(list)
    for p in sorted(placements, key=lambda item: item.start_at):
        new_by_task[p.task_id].append(p)

    unchanged: list[tuple[BlockSnapshot, PlannedPlacement]] = []
    updated: list[tuple[BlockSnapshot, PlannedPlacement, ChangeDraft]] = []
    created: list[PlannedPlacement] = []
    removed: list[tuple[BlockSnapshot, ChangeDraft]] = []

    all_keys = sorted(set(old_by_task) | set(new_by_task), key=lambda k: "" if k is None else str(k))
    for task_id in all_keys:
        olds = old_by_task.get(task_id, [])
        news = new_by_task.get(task_id, [])
        used_new: set[int] = set()
        rem_olds: list[BlockSnapshot] = []

        for old_b in olds:
            exact_idx = next(
                (
                    i
                    for i, p in enumerate(news)
                    if i not in used_new and p.start_at == old_b.start_at and p.end_at == old_b.end_at
                ),
                None,
            )
            if exact_idx is not None:
                used_new.add(exact_idx)
                unchanged.append((old_b, news[exact_idx]))
            else:
                rem_olds.append(old_b)

        rem_news = [p for i, p in enumerate(news) if i not in used_new]
        paired_count = min(len(rem_olds), len(rem_news))
        for old_b, new_p in zip(rem_olds[:paired_count], rem_news[:paired_count], strict=True):
            action = "resized" if old_b.start_at == new_p.start_at else "moved"
            draft = ChangeDraft(
                action=action,
                block_id=old_b.id,
                task_id=new_p.task_id,
                before_start_at=old_b.start_at,
                before_end_at=old_b.end_at,
                after_start_at=new_p.start_at,
                after_end_at=new_p.end_at,
                reason=format_change_reason(
                    action,
                    new_p.title,
                    before_start=old_b.start_at,
                    before_end=old_b.end_at,
                    after_start=new_p.start_at,
                    after_end=new_p.end_at,
                    trigger_label=trigger_label,
                    tz=tz,
                ),
            )
            updated.append((old_b, new_p, draft))

        for old_b in rem_olds[paired_count:]:
            draft = ChangeDraft(
                action="removed",
                block_id=None,
                task_id=old_b.task_id,
                before_start_at=old_b.start_at,
                before_end_at=old_b.end_at,
                after_start_at=None,
                after_end_at=None,
                reason=format_change_reason(
                    "removed",
                    old_b.title,
                    before_start=old_b.start_at,
                    before_end=old_b.end_at,
                    trigger_label=trigger_label,
                    tz=tz,
                ),
            )
            removed.append((old_b, draft))

        created.extend(rem_news[paired_count:])

    return ReconcileResult(unchanged=unchanged, updated=updated, created=created, removed=removed)
