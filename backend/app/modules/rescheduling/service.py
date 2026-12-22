"""Dynamic rescheduling, selective replanning, block execution actions, and change explanations."""

from datetime import UTC, datetime, timedelta
from typing import Any
from uuid import UUID
from zoneinfo import ZoneInfo

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.modules.availability.domain import free_windows
from app.modules.calendar import service as calendar_service
from app.modules.notifications import service as notifications_service
from app.modules.profile.models import Profile
from app.modules.profile.preferences import PlanningPreferences
from app.modules.progress import service as progress_service
from app.modules.progress.domain import apply_work_to_effort
from app.modules.progress.models import ProgressRecord
from app.modules.progress.schemas import ProgressRecordOut
from app.modules.rescheduling.domain import (
    BlockSnapshot,
    ChangeDraft,
    compute_affected_horizon,
    format_change_reason,
    reconcile_placements,
    round_up_5m,
)
from app.modules.rescheduling.schemas import (
    BlockCompleteIn,
    BlockCompleteOut,
    BlockMissIn,
    BlockMissOut,
    BlockPartialIn,
    BlockPartialOut,
    CatchUpOut,
    ReschedulingSummaryOut,
    ScheduleBlockUpdate,
    ScheduleChangeOut,
    ScheduleChangesOut,
)
from app.modules.scheduling import service as scheduling_service
from app.modules.scheduling.engine import allocator, validator
from app.modules.scheduling.engine.types import context_hash
from app.modules.scheduling.models import ScheduleBlock, ScheduleChange, ScheduleRun
from app.modules.scheduling.schemas import ScheduleBlockOut, ScheduleGenerateOut, ScheduleRunOut
from app.modules.tasks.models import Task
from app.modules.tasks.schemas import TaskOut
from app.shared.ownership import get_owned
from app.shared.time import local_date

MIN_MANUAL_DURATION = timedelta(minutes=5)
MAX_MANUAL_DURATION = timedelta(hours=12)

_TRIGGER_LABELS: dict[str, str] = {
    "manual": "manual adjustment",
    "missed_session": "missed session",
    "progress_changed": "progress update",
    "task_created": "new task added",
    "deadline_changed": "deadline change",
    "availability_changed": "availability change",
    "calendar_changed": "calendar update",
    "system": "schedule sync",
    "onboarding": "initial plan",
}


def _check_stale(
    profile: Profile,
    block: ScheduleBlock,
    version: int | None,
    expected_planning_version: int | None,
) -> None:
    if version is not None and version != block.version:
        raise AppError(409, "VERSION_CONFLICT", "This schedule block changed elsewhere. Refresh and try again.")
    if expected_planning_version is not None and expected_planning_version != profile.planning_version:
        raise AppError(409, "VERSION_CONFLICT", "Your schedule changed elsewhere. Refresh and try again.")


def _block_minutes(block: ScheduleBlock) -> int:
    return max(1, int((block.end_at - block.start_at).total_seconds() // 60))


def _require_run(run: ScheduleRun | None) -> ScheduleRun:
    if run is None:
        raise AppError(500, "SCHEDULER_VALIDATION_FAILED", "Reschedule run was not persisted.")
    return run


# Replans that may deserve a notice: reason → (category, title).
_NOTIFY = {
    "calendar_changed": ("schedule_change", "Your calendar changed, so your plan did too"),
    "system": ("weekly_review", "Your week has been rebalanced"),
}


async def _reschedule_locked(
    db: AsyncSession,
    profile: Profile,
    *,
    start: datetime | None = None,
    end: datetime | None = None,
    reason: str = "manual",
    trigger_label: str | None = None,
    pivot_at: datetime | None = None,
    focus_task_id: UUID | None = None,
    idempotency_key: str | None = None,
    record_noop_run: bool = True,
    extra_changes: list[ChangeDraft] | None = None,
    notify_user: bool = False,
) -> tuple[ScheduleRun | None, int]:
    """Recompute affected future schedule slots inside the caller's locked transaction."""
    tz = ZoneInfo(profile.timezone)
    now = datetime.now(UTC)

    if (start is None) ^ (end is None):
        raise AppError(422, "VALIDATION_ERROR", "Request validation failed.", {"start": "Provide both start and end."})
    if start is not None and end is not None:
        if end <= start or (end - start) > scheduling_service.MAX_WINDOW:
            raise AppError(422, "INVALID_RANGE", "Planning window must be positive and at most 31 days.")

    if focus_task_id is not None:
        await get_owned(db, Task, focus_task_id, profile.id, "TASK_NOT_FOUND")

    open_tasks = (
        (
            await db.execute(
                select(Task).where(
                    Task.user_id == profile.id,
                    Task.status.in_(("todo", "in_progress", "paused")),
                    Task.remaining_minutes > 0,
                )
            )
        )
        .scalars()
        .all()
    )
    deadlines = [t.deadline for t in open_tasks if focus_task_id is None or t.id == focus_task_id]
    latest_horizon_run = (
        await db.execute(
            select(ScheduleRun)
            .where(
                ScheduleRun.user_id == profile.id,
                (ScheduleRun.window_end - ScheduleRun.window_start) >= timedelta(days=1),
            )
            .order_by(ScheduleRun.created_at.desc())
            .limit(1)
        )
    ).scalar_one_or_none()
    min_start = latest_horizon_run.window_start if latest_horizon_run is not None else None
    min_end = latest_horizon_run.window_end if latest_horizon_run is not None else None

    window_start, window_end = compute_affected_horizon(
        reason,
        tz,
        now,
        requested_start=start,
        requested_end=end,
        pivot_at=pivot_at,
        min_start=min_start,
        min_end=min_end,
        deadlines=deadlines,
    )

    existing_blocks = list(
        (
            await db.execute(
                select(ScheduleBlock)
                .where(
                    ScheduleBlock.user_id == profile.id,
                    ScheduleBlock.source == "scheduler",
                    ScheduleBlock.status == "planned",
                    ScheduleBlock.is_locked.is_(False),
                    ScheduleBlock.start_at >= window_start,
                    ScheduleBlock.start_at < window_end,
                )
                .order_by(ScheduleBlock.start_at, ScheduleBlock.id)
            )
        ).scalars()
    )
    existing_by_id = {b.id: b for b in existing_blocks}
    snapshots = [BlockSnapshot(b.id, b.task_id, b.title, b.start_at, b.end_at) for b in existing_blocks]

    ctx = await scheduling_service.build_context(db, profile.id, window_start, window_end, tz=tz, now=now)
    out = allocator.schedule(ctx)
    validator.validate_output(ctx, out)

    label = trigger_label or _TRIGGER_LABELS.get(reason, "schedule update")
    reconciled = reconcile_placements(snapshots, out.placements, trigger_label=label, tz=tz)
    extras = list(extra_changes or ())
    has_diff = bool(reconciled.updated or reconciled.created or reconciled.removed or extras)
    if not record_noop_run and not has_diff:
        return None, 0

    warning_dicts: list[dict[str, Any]] = [{"code": w.code, "message": w.message} for w in out.warnings]
    run = ScheduleRun(
        user_id=profile.id,
        status="completed",
        reason=reason,
        window_start=window_start,
        window_end=window_end,
        input_hash=context_hash(ctx),
        blocks_created=len(reconciled.created),
        blocks_updated=len(reconciled.updated),
        blocks_removed=len(reconciled.removed),
        unscheduled_minutes=out.unscheduled_minutes,
        warnings=warning_dicts,
        idempotency_key=idempotency_key,
    )
    db.add(run)
    await db.flush()

    changes_to_add: list[ScheduleChange] = [
        ScheduleChange(
            user_id=profile.id,
            schedule_run_id=run.id,
            block_id=d.block_id,
            task_id=d.task_id,
            action=d.action,
            before_start_at=d.before_start_at,
            before_end_at=d.before_end_at,
            after_start_at=d.after_start_at,
            after_end_at=d.after_end_at,
            reason=d.reason,
        )
        for d in extras
    ]

    for old_snap, new_p, draft in reconciled.updated:
        orm_block = existing_by_id[old_snap.id]
        orm_block.schedule_run_id = run.id
        orm_block.start_at = new_p.start_at
        orm_block.end_at = new_p.end_at
        orm_block.explain_reason = new_p.explain_reason
        orm_block.version += 1
        changes_to_add.append(
            ScheduleChange(
                user_id=profile.id,
                schedule_run_id=run.id,
                block_id=orm_block.id,
                task_id=orm_block.task_id,
                action=draft.action,
                before_start_at=draft.before_start_at,
                before_end_at=draft.before_end_at,
                after_start_at=draft.after_start_at,
                after_end_at=draft.after_end_at,
                reason=draft.reason,
            )
        )

    for old_snap, draft in reconciled.removed:
        await db.delete(existing_by_id[old_snap.id])
        changes_to_add.append(
            ScheduleChange(
                user_id=profile.id,
                schedule_run_id=run.id,
                block_id=None,
                task_id=draft.task_id,
                action=draft.action,
                before_start_at=draft.before_start_at,
                before_end_at=draft.before_end_at,
                reason=draft.reason,
            )
        )

    await db.flush()

    new_blocks = [
        ScheduleBlock(
            user_id=profile.id,
            schedule_run_id=run.id,
            task_id=p.task_id,
            title=p.title,
            kind="session",
            status="planned",
            source="scheduler",
            start_at=p.start_at,
            end_at=p.end_at,
            is_locked=False,
            explain_reason=p.explain_reason,
        )
        for p in reconciled.created
    ]
    if new_blocks:
        db.add_all(new_blocks)
        await db.flush()
        for blk in new_blocks:
            changes_to_add.append(
                ScheduleChange(
                    user_id=profile.id,
                    schedule_run_id=run.id,
                    block_id=blk.id,
                    task_id=blk.task_id,
                    action="created",
                    after_start_at=blk.start_at,
                    after_end_at=blk.end_at,
                    reason=format_change_reason(
                        "created",
                        blk.title,
                        after_start=blk.start_at,
                        after_end=blk.end_at,
                        trigger_label=label,
                        tz=tz,
                    ),
                )
            )

    if changes_to_add:
        db.add_all(changes_to_add)
        await db.flush()

    profile.planning_version += 1
    await db.flush()
    # Notify only for changes the user didn't make: weekly review (system) or callers that ask (provider syncs).
    if changes_to_add and reason in _NOTIFY and (notify_user or reason == "system"):
        category, title = _NOTIFY[reason]
        n = len(changes_to_add)
        await notifications_service.notify(
            db,
            profile.id,
            category,
            title,
            body=f"{n} {'session' if n == 1 else 'sessions'} moved. Tap to see what changed and why.",
            deep_link="/plan?horizon=upcoming",
            dedupe_key=f"replan:{run.id if run else profile.planning_version}",
            payload={"schedule_run_id": str(run.id)} if run else {},
        )
    return run, len(changes_to_add)


async def reschedule(
    db: AsyncSession,
    user_id: UUID,
    *,
    start: datetime | None = None,
    end: datetime | None = None,
    task_id: UUID | None = None,
    reason: str = "manual",
    expected_planning_version: int | None = None,
    idempotency_key: str | None = None,
) -> ScheduleGenerateOut:
    if idempotency_key is not None:
        existing = (
            await db.execute(
                select(ScheduleRun).where(
                    ScheduleRun.user_id == user_id,
                    ScheduleRun.idempotency_key == idempotency_key,
                )
            )
        ).scalar_one_or_none()
        if existing is not None:
            prof = await scheduling_service.lock_profile(db, user_id)
            return scheduling_service.run_to_generate_out(existing, prof.planning_version)

    profile = await scheduling_service.lock_profile(db, user_id)
    if expected_planning_version is not None and expected_planning_version != profile.planning_version:
        raise AppError(409, "VERSION_CONFLICT", "Your schedule changed elsewhere. Refresh and try again.")

    run_opt, _ = await _reschedule_locked(
        db,
        profile,
        start=start,
        end=end,
        reason=reason,
        focus_task_id=task_id,
        idempotency_key=idempotency_key,
        record_noop_run=True,
    )
    return scheduling_service.run_to_generate_out(_require_run(run_opt), profile.planning_version)


async def trigger_for_mutation(
    db: AsyncSession,
    user_id: UUID,
    *,
    reason: str,
    trigger_label: str | None = None,
    pivot_at: datetime | None = None,
    notify_user: bool = False,
) -> ScheduleRun | None:
    """Replan affected future slots if the user already has a generated schedule."""
    has_run = (
        await db.execute(select(ScheduleRun.id).where(ScheduleRun.user_id == user_id).limit(1))
    ).scalar_one_or_none()
    if has_run is None:
        return None
    profile = await scheduling_service.lock_profile(db, user_id)
    run, _ = await _reschedule_locked(
        db,
        profile,
        reason=reason,
        trigger_label=trigger_label,
        pivot_at=pivot_at,
        record_noop_run=False,
        notify_user=notify_user,
    )
    return run


async def update_block(
    db: AsyncSession,
    user_id: UUID,
    block_id: UUID,
    body: ScheduleBlockUpdate,
    *,
    expected_version: int | None = None,
) -> ScheduleBlock:
    profile = await scheduling_service.lock_profile(db, user_id)
    block = await get_owned(db, ScheduleBlock, block_id, user_id, scheduling_service.BLOCK_NOT_FOUND)
    effective_version = expected_version if expected_version is not None else body.version
    _check_stale(profile, block, effective_version, body.expected_planning_version)

    if block.kind != "session" or block.status not in {"planned", "partially_completed"}:
        raise AppError(
            409, "INVALID_STATUS_TRANSITION", f"A {block.kind} block in {block.status} state can't be moved."
        )

    new_start = body.start_at if body.start_at is not None else block.start_at
    new_end = body.end_at if body.end_at is not None else block.end_at
    time_changed = new_start != block.start_at or new_end != block.end_at

    if time_changed:
        duration = new_end - new_start
        if duration < MIN_MANUAL_DURATION or duration > MAX_MANUAL_DURATION:
            raise AppError(
                422,
                "VALIDATION_ERROR",
                "Request validation failed.",
                {"end_at": "Block must last between 5 minutes and 12 hours."},
            )
        fixed = await calendar_service.occurrences(
            db, user_id, new_start - timedelta(days=1), new_end + timedelta(days=1), fixed_only=True
        )
        for occ in fixed:
            if occ.start_at < new_end and occ.end_at > new_start:
                raise AppError(
                    409,
                    "SCHEDULE_CONFLICT",
                    f"Overlaps “{occ.title}”.",
                    {"conflict_event_id": str(occ.event_id), "conflict_start_at": occ.start_at.isoformat()},
                )
        other = (
            await db.execute(
                select(ScheduleBlock)
                .where(
                    ScheduleBlock.user_id == user_id,
                    ScheduleBlock.id != block.id,
                    ScheduleBlock.status != "cancelled",
                    ScheduleBlock.start_at < new_end,
                    ScheduleBlock.end_at > new_start,
                )
                .limit(1)
            )
        ).scalar_one_or_none()
        if other is not None:
            raise AppError(
                409,
                "SCHEDULE_CONFLICT",
                f"Overlaps scheduled block “{other.title}”.",
                {"conflict_block_id": str(other.id), "conflict_start_at": other.start_at.isoformat()},
            )

        tz = ZoneInfo(profile.timezone)
        first_day = local_date(new_start, tz)
        last_day = local_date(new_end - timedelta(seconds=1), tz)
        rules = await scheduling_service.effective_rules(db, user_id, PlanningPreferences.from_raw(profile.preferences))
        windows = free_windows(rules, [(o.start_at, o.end_at) for o in fixed], tz, first_day, last_day)
        if not any(s <= new_start and new_end <= e for s, e in windows):
            raise AppError(409, "OUTSIDE_AVAILABILITY", "Selected time falls outside your available study hours.")

        old_start, old_end = block.start_at, block.end_at
        action = "resized" if old_start == new_start else "moved"
        reason_text = format_change_reason(
            action,
            block.title,
            before_start=old_start,
            before_end=old_end,
            after_start=new_start,
            after_end=new_end,
            trigger_label="manual move",
            tz=tz,
        )
        run = ScheduleRun(
            user_id=user_id,
            status="completed",
            reason="manual",
            window_start=min(old_start, new_start),
            window_end=max(old_end, new_end),
            blocks_updated=1,
        )
        db.add(run)
        await db.flush()
        block.schedule_run_id = run.id
        block.start_at = new_start
        block.end_at = new_end
        block.explain_reason = reason_text
        db.add(
            ScheduleChange(
                user_id=user_id,
                schedule_run_id=run.id,
                block_id=block.id,
                task_id=block.task_id,
                action=action,
                before_start_at=old_start,
                before_end_at=old_end,
                after_start_at=new_start,
                after_end_at=new_end,
                reason=reason_text,
            )
        )
        await progress_service.record_activity(
            db,
            user_id,
            "manual_reschedule",
            task_id=block.task_id,
            metadata={"block_id": str(block.id), "start_at": new_start.isoformat(), "end_at": new_end.isoformat()},
        )

    if body.is_locked is not None:
        block.is_locked = body.is_locked

    block.version += 1
    profile.planning_version += 1
    await db.flush()
    return block


CATCH_UP_LOOKBACK = timedelta(days=14)


async def catch_up_missed(db: AsyncSession, user_id: UUID) -> CatchUpOut:
    """Marks planned sessions that ended without being done as missed, then replans the rest once.

    A skipped day otherwise stays "planned" in the past. Each missed session keeps its task's remaining effort,
    so one reschedule spreads that work over the free time ahead (soft-capped at the daily target).
    """
    profile = await scheduling_service.lock_profile(db, user_id)
    tz = ZoneInfo(profile.timezone)
    now = datetime.now(UTC)
    stale = list(
        (
            await db.execute(
                select(ScheduleBlock)
                .where(
                    ScheduleBlock.user_id == user_id,
                    ScheduleBlock.kind == "session",
                    ScheduleBlock.status == "planned",
                    ScheduleBlock.end_at <= now,
                    ScheduleBlock.end_at > now - CATCH_UP_LOOKBACK,
                )
                .order_by(ScheduleBlock.start_at)
            )
        ).scalars()
    )
    if not stale:
        return CatchUpOut(missed_count=0, planning_version=profile.planning_version)

    drafts: list[ChangeDraft] = []
    for block in stale:
        block.status = "missed"
        block.version += 1
        task = await _task_for(db, user_id, block.task_id)
        await progress_service.record_progress(
            db,
            user_id,
            task_id=block.task_id,
            goal_id=task.goal_id if task is not None else None,
            schedule_block_id=block.id,
            planned_minutes=_block_minutes(block),
            actual_minutes=0,
            remaining_minutes=task.remaining_minutes if task is not None else _block_minutes(block),
            status="missed",
            recorded_at=now,
        )
        drafts.append(
            ChangeDraft(
                action="missed",
                block_id=block.id,
                task_id=block.task_id,
                before_start_at=block.start_at,
                before_end_at=block.end_at,
                reason=format_change_reason("missed", block.title, before_start=block.start_at, tz=tz),
            )
        )
    await progress_service.record_activity(
        db, user_id, "session_skipped", metadata={"auto_catch_up": True, "count": len(stale)}
    )
    await db.flush()
    n = len(stale)
    run_opt, count = await _reschedule_locked(
        db,
        profile,
        reason="missed_session",
        trigger_label=f"{n} missed session{'s' if n != 1 else ''}",
        pivot_at=round_up_5m(now),
        record_noop_run=True,
        extra_changes=drafts,
    )
    run = _require_run(run_opt)
    return CatchUpOut(
        missed_count=n,
        rescheduling=ReschedulingSummaryOut(
            triggered=True, status="completed", schedule_run_id=run.id, changes_count=count
        ),
        planning_version=profile.planning_version,
    )


async def _task_for(db: AsyncSession, user_id: UUID, task_id: UUID | None) -> Task | None:
    if task_id is None:
        return None
    return (await db.execute(select(Task).where(Task.id == task_id, Task.user_id == user_id))).scalar_one_or_none()


async def complete_block(
    db: AsyncSession,
    user_id: UUID,
    block_id: UUID,
    body: BlockCompleteIn,
    *,
    expected_version: int | None = None,
) -> BlockCompleteOut:
    profile = await scheduling_service.lock_profile(db, user_id)
    block = await get_owned(db, ScheduleBlock, block_id, user_id, scheduling_service.BLOCK_NOT_FOUND)
    # Doc 18 §24 completion conflict: if already completed, safely return server-authoritative completion
    # without double-counting effort; still reject missed/cancelled blocks.
    if block.kind == "session" and block.status == "completed":
        existing_prog = (
            (
                await db.execute(
                    select(ProgressRecord)
                    .where(ProgressRecord.user_id == user_id, ProgressRecord.schedule_block_id == block.id)
                    .order_by(ProgressRecord.recorded_at.desc(), ProgressRecord.created_at.desc())
                    .limit(1)
                )
            )
            .scalars()
            .first()
        )
        task = await _task_for(db, user_id, block.task_id)
        planned_mins = _block_minutes(block)
        progress_out = (
            ProgressRecordOut.model_validate(existing_prog)
            if existing_prog is not None
            else ProgressRecordOut(
                id=block.id,
                task_id=block.task_id,
                goal_id=task.goal_id if task else None,
                schedule_block_id=block.id,
                focus_session_id=None,
                planned_minutes=planned_mins,
                actual_minutes=planned_mins,
                remaining_minutes=task.remaining_minutes if task else 0,
                status="completed",
                recorded_at=block.updated_at,
                created_at=block.updated_at,
            )
        )
        return BlockCompleteOut(
            block=ScheduleBlockOut.model_validate(block),
            progress=progress_out,
            task=TaskOut.model_validate(task) if task else None,
            schedule_updated=False,
            schedule_run_id=None,
            planning_version=profile.planning_version,
        )
    effective_version = expected_version if expected_version is not None else body.version
    _check_stale(profile, block, effective_version, body.expected_planning_version)
    if block.kind != "session" or block.status not in {"planned", "partially_completed"}:
        raise AppError(409, "INVALID_STATUS_TRANSITION", f"A {block.status} block can't be completed.")

    tz = ZoneInfo(profile.timezone)
    now = datetime.now(UTC)
    planned_mins = _block_minutes(block)
    worked = body.actual_minutes if body.actual_minutes is not None else planned_mins
    block.status = "completed"
    block.version += 1

    task = await _task_for(db, user_id, block.task_id)
    goal_id = task.goal_id if task is not None else None
    remaining_after = 0
    if task is not None:
        new_rem, new_actual, _ = apply_work_to_effort(
            task.original_estimate_minutes,
            task.remaining_minutes,
            task.actual_minutes,
            worked,
            mark_completed=body.mark_task_completed,
        )
        task.remaining_minutes = new_rem
        task.actual_minutes = new_actual
        if body.mark_task_completed or new_rem == 0:
            task.status = "completed"
            task.completed_at = now
        elif task.status == "todo":
            task.status = "in_progress"
        task.version += 1
        remaining_after = new_rem

    await db.flush()
    progress = await progress_service.record_progress(
        db,
        user_id,
        task_id=block.task_id,
        goal_id=goal_id,
        schedule_block_id=block.id,
        planned_minutes=planned_mins,
        actual_minutes=worked,
        remaining_minutes=remaining_after,
        status="completed",
        recorded_at=now,
    )
    await progress_service.record_activity(
        db,
        user_id,
        "session_completed",
        task_id=block.task_id,
        goal_id=goal_id,
        metadata={"block_id": str(block.id), "actual_minutes": worked},
    )

    draft = ChangeDraft(
        action="completed",
        block_id=block.id,
        task_id=block.task_id,
        before_start_at=block.start_at,
        before_end_at=block.end_at,
        after_start_at=block.start_at,
        after_end_at=block.end_at,
        reason=format_change_reason("completed", block.title, tz=tz, actual_minutes=worked),
    )
    pivot = max(round_up_5m(now), block.end_at)
    run_opt, _ = await _reschedule_locked(
        db,
        profile,
        reason="progress_changed",
        trigger_label=f"completed '{block.title}'",
        pivot_at=pivot,
        record_noop_run=True,
        extra_changes=[draft],
    )
    run = _require_run(run_opt)
    schedule_updated = (run.blocks_created + run.blocks_updated + run.blocks_removed) > 0
    return BlockCompleteOut(
        block=ScheduleBlockOut.model_validate(block),
        progress=ProgressRecordOut.model_validate(progress),
        task=TaskOut.model_validate(task) if task is not None else None,
        schedule_updated=schedule_updated,
        schedule_run_id=run.id,
        planning_version=profile.planning_version,
    )


async def miss_block(
    db: AsyncSession,
    user_id: UUID,
    block_id: UUID,
    body: BlockMissIn,
    *,
    expected_version: int | None = None,
) -> BlockMissOut:
    profile = await scheduling_service.lock_profile(db, user_id)
    block = await get_owned(db, ScheduleBlock, block_id, user_id, scheduling_service.BLOCK_NOT_FOUND)
    effective_version = expected_version if expected_version is not None else body.version
    _check_stale(profile, block, effective_version, body.expected_planning_version)
    if block.kind != "session" or block.status not in {"planned", "partially_completed"}:
        raise AppError(409, "INVALID_STATUS_TRANSITION", f"A {block.status} block can't be marked missed.")

    tz = ZoneInfo(profile.timezone)
    now = datetime.now(UTC)
    planned_mins = _block_minutes(block)
    block.status = "missed"
    block.version += 1

    task = await _task_for(db, user_id, block.task_id)
    goal_id = task.goal_id if task is not None else None
    remaining = task.remaining_minutes if task is not None else planned_mins
    await db.flush()

    progress = await progress_service.record_progress(
        db,
        user_id,
        task_id=block.task_id,
        goal_id=goal_id,
        schedule_block_id=block.id,
        planned_minutes=planned_mins,
        actual_minutes=0,
        remaining_minutes=remaining,
        status="missed",
        recorded_at=now,
    )
    await progress_service.record_activity(
        db,
        user_id,
        "session_skipped",
        task_id=block.task_id,
        goal_id=goal_id,
        metadata={"block_id": str(block.id), **({"reason": body.reason} if body.reason else {})},
    )

    draft = ChangeDraft(
        action="missed",
        block_id=block.id,
        task_id=block.task_id,
        before_start_at=block.start_at,
        before_end_at=block.end_at,
        reason=format_change_reason("missed", block.title, before_start=block.start_at, tz=tz),
    )

    if body.reschedule:
        pivot = max(round_up_5m(now), block.end_at)
        run_opt, count = await _reschedule_locked(
            db,
            profile,
            reason="missed_session",
            trigger_label=f"missed '{block.title}'",
            pivot_at=pivot,
            record_noop_run=True,
            extra_changes=[draft],
        )
        run = _require_run(run_opt)
        summary = ReschedulingSummaryOut(
            triggered=True, status="completed", schedule_run_id=run.id, changes_count=count
        )
    else:
        run = ScheduleRun(
            user_id=user_id,
            status="completed",
            reason="missed_session",
            window_start=block.start_at,
            window_end=block.end_at,
        )
        db.add(run)
        await db.flush()
        db.add(
            ScheduleChange(
                user_id=user_id,
                schedule_run_id=run.id,
                block_id=block.id,
                task_id=block.task_id,
                action="missed",
                before_start_at=block.start_at,
                before_end_at=block.end_at,
                reason=draft.reason,
            )
        )
        profile.planning_version += 1
        await db.flush()
        summary = ReschedulingSummaryOut(triggered=False, status="skipped", schedule_run_id=run.id, changes_count=1)

    return BlockMissOut(
        block=ScheduleBlockOut.model_validate(block),
        progress=ProgressRecordOut.model_validate(progress),
        rescheduling=summary,
        planning_version=profile.planning_version,
    )


async def partial_block(
    db: AsyncSession,
    user_id: UUID,
    block_id: UUID,
    body: BlockPartialIn,
    *,
    expected_version: int | None = None,
) -> BlockPartialOut:
    profile = await scheduling_service.lock_profile(db, user_id)
    block = await get_owned(db, ScheduleBlock, block_id, user_id, scheduling_service.BLOCK_NOT_FOUND)
    effective_version = expected_version if expected_version is not None else body.version
    _check_stale(profile, block, effective_version, body.expected_planning_version)
    if block.kind != "session" or block.status not in {"planned", "partially_completed"}:
        raise AppError(409, "INVALID_STATUS_TRANSITION", f"A {block.status} block can't record partial progress.")

    tz = ZoneInfo(profile.timezone)
    now = datetime.now(UTC)
    planned_mins = _block_minutes(block)
    block.status = "partially_completed"
    block.version += 1

    task = await _task_for(db, user_id, block.task_id)
    goal_id = task.goal_id if task is not None else None
    if task is not None:
        new_rem, new_actual, _ = apply_work_to_effort(
            task.original_estimate_minutes,
            task.remaining_minutes,
            task.actual_minutes,
            body.actual_minutes,
            mark_completed=False,
        )
        task.remaining_minutes = new_rem
        task.actual_minutes = new_actual
        if new_rem == 0:
            task.status = "completed"
            task.completed_at = now
        elif task.status == "todo":
            task.status = "in_progress"
        task.version += 1
    else:
        new_rem = max(0, planned_mins - body.actual_minutes)

    await db.flush()
    progress = await progress_service.record_progress(
        db,
        user_id,
        task_id=block.task_id,
        goal_id=goal_id,
        schedule_block_id=block.id,
        planned_minutes=planned_mins,
        actual_minutes=body.actual_minutes,
        remaining_minutes=new_rem,
        status="partial",
        recorded_at=now,
    )
    await progress_service.record_activity(
        db,
        user_id,
        "session_partial",
        task_id=block.task_id,
        goal_id=goal_id,
        metadata={"block_id": str(block.id), "actual_minutes": body.actual_minutes, "remaining_minutes": new_rem},
    )

    draft = ChangeDraft(
        action="partially_completed",
        block_id=block.id,
        task_id=block.task_id,
        before_start_at=block.start_at,
        before_end_at=block.end_at,
        after_start_at=block.start_at,
        after_end_at=block.end_at,
        reason=format_change_reason("partially_completed", block.title, tz=tz, actual_minutes=body.actual_minutes),
    )
    pivot = max(round_up_5m(now), block.end_at)
    run_opt, count = await _reschedule_locked(
        db,
        profile,
        reason="progress_changed",
        trigger_label=f"logged {body.actual_minutes}m on '{block.title}'",
        pivot_at=pivot,
        record_noop_run=True,
        extra_changes=[draft],
    )
    run = _require_run(run_opt)
    return BlockPartialOut(
        block=ScheduleBlockOut.model_validate(block),
        task=TaskOut.model_validate(task) if task is not None else None,
        progress=ProgressRecordOut.model_validate(progress),
        rescheduling=ReschedulingSummaryOut(
            triggered=True, status="completed", schedule_run_id=run.id, changes_count=count
        ),
        planning_version=profile.planning_version,
    )


async def list_changes(
    db: AsyncSession,
    user_id: UUID,
    *,
    since: datetime | None = None,
    run_id: UUID | None = None,
    limit: int = 50,
) -> ScheduleChangesOut:
    prof = (await db.execute(select(Profile).where(Profile.id == user_id))).scalar_one_or_none()
    planning_version = prof.planning_version if prof is not None else 1

    query = select(ScheduleChange).where(ScheduleChange.user_id == user_id)
    if since is not None:
        query = query.where(ScheduleChange.created_at >= since)
    if run_id is not None:
        query = query.where(ScheduleChange.schedule_run_id == run_id)
    rows = list(
        (await db.execute(query.order_by(ScheduleChange.created_at.desc(), ScheduleChange.id).limit(limit))).scalars()
    )
    task_ids = {r.task_id for r in rows if r.task_id is not None}
    task_titles: dict[UUID, str] = {}
    if task_ids:
        t_rows = await db.execute(select(Task.id, Task.title).where(Task.user_id == user_id, Task.id.in_(task_ids)))
        task_titles = {tid: title for tid, title in t_rows}

    latest_run = (
        await db.execute(
            select(ScheduleRun).where(ScheduleRun.user_id == user_id).order_by(ScheduleRun.created_at.desc()).limit(1)
        )
    ).scalar_one_or_none()

    return ScheduleChangesOut(
        items=[
            ScheduleChangeOut(
                id=r.id,
                schedule_run_id=r.schedule_run_id,
                block_id=r.block_id,
                task_id=r.task_id,
                task_title=task_titles.get(r.task_id) if r.task_id is not None else None,
                action=r.action,
                before_start_at=r.before_start_at,
                before_end_at=r.before_end_at,
                after_start_at=r.after_start_at,
                after_end_at=r.after_end_at,
                reason=r.reason,
                created_at=r.created_at,
            )
            for r in rows
        ],
        latest_run=ScheduleRunOut.model_validate(latest_run) if latest_run is not None else None,
        planning_version=planning_version,
    )
