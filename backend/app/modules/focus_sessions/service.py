from datetime import UTC, datetime
from typing import Any
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.modules.focus_sessions import domain
from app.modules.focus_sessions.models import FocusSession
from app.modules.focus_sessions.schemas import FocusFinish, FocusFinishOut, FocusNoteUpdate, FocusSessionOut, FocusStart
from app.modules.progress import service as progress_service
from app.modules.progress.domain import apply_work_to_effort
from app.modules.progress.models import ProgressRecord
from app.modules.progress.schemas import ProgressRecordOut
from app.modules.tasks.models import Task
from app.modules.tasks.schemas import TaskOut
from app.shared.ownership import get_owned
from app.shared.pagination import PageParams, paginate

NOT_FOUND = "FOCUS_SESSION_NOT_FOUND"


async def list_sessions(
    db: AsyncSession, user_id: UUID, params: PageParams, *, task_id: UUID | None = None
) -> dict[str, Any]:
    query = select(FocusSession).where(FocusSession.user_id == user_id)
    if task_id is not None:
        query = query.where(FocusSession.task_id == task_id)
    result = await paginate(db, query.order_by(FocusSession.started_at.desc(), FocusSession.id), params)
    result["items"] = [FocusSessionOut.model_validate(s) for s in result["items"]]
    return result


async def get_session_row(db: AsyncSession, user_id: UUID, session_id: UUID) -> FocusSession:
    return await get_owned(db, FocusSession, session_id, user_id, NOT_FOUND)


async def start_session(db: AsyncSession, user_id: UUID, body: FocusStart) -> FocusSession:
    task = await get_owned(db, Task, body.task_id, user_id, "TASK_NOT_FOUND")
    if task.status in {"completed", "cancelled", "archived"}:
        raise AppError(
            409,
            "INVALID_STATUS_TRANSITION",
            f"Can't start focus on a {task.status} task.",
            {"status": task.status},
        )
    planned = body.planned_minutes or (
        task.remaining_minutes if task.remaining_minutes > 0 else task.original_estimate_minutes
    )
    now = datetime.now(UTC)
    session = FocusSession(
        user_id=user_id,
        task_id=task.id,
        schedule_block_id=body.schedule_block_id,
        status="active",
        started_at=now,
        planned_minutes=planned,
        note=body.note if body.note is not None else task.note,
    )
    if task.status in {"todo", "paused", "skipped"}:
        task.status = "in_progress"
        task.version += 1
    db.add(session)
    await db.flush()
    await progress_service.record_activity(
        db,
        user_id,
        "session_started",
        task_id=task.id,
        goal_id=task.goal_id,
        metadata={"focus_session_id": str(session.id), "planned_minutes": planned},
    )
    return session


async def pause_session(db: AsyncSession, user_id: UUID, session_id: UUID) -> FocusSession:
    session = await get_session_row(db, user_id, session_id)
    if session.status == "paused":
        return session
    if session.status != "active":
        raise AppError(409, "INVALID_STATUS_TRANSITION", f"A {session.status} focus session can't be paused.")
    session.status = "paused"
    session.paused_at = datetime.now(UTC)
    session.version += 1
    await db.flush()
    task = await _task_for(db, user_id, session.task_id)
    await progress_service.record_activity(
        db,
        user_id,
        "session_paused",
        task_id=session.task_id,
        goal_id=task.goal_id if task else None,
        metadata={"focus_session_id": str(session.id)},
    )
    return session


async def resume_session(db: AsyncSession, user_id: UUID, session_id: UUID) -> FocusSession:
    session = await get_session_row(db, user_id, session_id)
    if session.status == "active":
        return session
    if session.status != "paused" or session.paused_at is None:
        raise AppError(409, "INVALID_STATUS_TRANSITION", f"A {session.status} focus session can't be resumed.")
    now = datetime.now(UTC)
    session.paused_total_seconds += domain.pause_duration_seconds(session.paused_at, now)
    session.paused_at = None
    session.status = "active"
    session.version += 1
    await db.flush()
    task = await _task_for(db, user_id, session.task_id)
    await progress_service.record_activity(
        db,
        user_id,
        "session_resumed",
        task_id=session.task_id,
        goal_id=task.goal_id if task else None,
        metadata={"focus_session_id": str(session.id)},
    )
    return session


async def finish_session(db: AsyncSession, user_id: UUID, session_id: UUID, body: FocusFinish) -> FocusFinishOut:
    session = await get_session_row(db, user_id, session_id)
    if session.status == "finished":
        existing = (
            await db.execute(select(ProgressRecord).where(ProgressRecord.focus_session_id == session.id))
        ).scalar_one()
        task = await _task_for(db, user_id, session.task_id)
        return FocusFinishOut(
            session=FocusSessionOut.model_validate(session),
            task=TaskOut.model_validate(task) if task else None,
            progress=ProgressRecordOut.model_validate(existing),
        )
    if session.status == "abandoned":
        raise AppError(409, "INVALID_STATUS_TRANSITION", "An abandoned focus session can't be finished.")

    now = datetime.now(UTC)
    if session.paused_at is not None:
        session.paused_total_seconds += domain.pause_duration_seconds(session.paused_at, now)
        session.paused_at = None

    worked = (
        body.actual_minutes
        if body.actual_minutes is not None
        else domain.elapsed_minutes(session.started_at, session.paused_total_seconds, None, now)
    )
    session.status = "finished"
    session.finished_at = now
    session.actual_minutes = worked
    if body.note is not None:
        session.note = body.note
    session.version += 1

    task = await _task_for(db, user_id, session.task_id)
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
        if body.mark_task_completed:
            task.status = "completed"
            task.completed_at = now
        if body.note is not None:
            task.note = body.note
        task.version += 1
        goal_id = task.goal_id
    else:
        new_rem = max(0, session.planned_minutes - worked)
        goal_id = None

    prog_status = "completed" if (body.mark_task_completed or worked >= session.planned_minutes) else "partial"
    if session.schedule_block_id is not None:
        from app.modules.scheduling.models import ScheduleBlock

        blk = (
            await db.execute(
                select(ScheduleBlock).where(
                    ScheduleBlock.id == session.schedule_block_id,
                    ScheduleBlock.user_id == user_id,
                )
            )
        ).scalar_one_or_none()
        if blk is not None and blk.status in {"planned", "partially_completed"}:
            blk.status = "completed" if prog_status == "completed" else "partially_completed"
            blk.version += 1

    await db.flush()
    progress = await progress_service.record_progress(
        db,
        user_id,
        task_id=session.task_id,
        goal_id=goal_id,
        schedule_block_id=session.schedule_block_id,
        focus_session_id=session.id,
        planned_minutes=session.planned_minutes,
        actual_minutes=worked,
        remaining_minutes=new_rem,
        status=prog_status,
        recorded_at=now,
    )
    await progress_service.record_activity(
        db,
        user_id,
        "session_completed",
        task_id=session.task_id,
        goal_id=goal_id,
        metadata={"focus_session_id": str(session.id), "actual_minutes": worked},
    )
    from app.modules.rescheduling import service as rescheduling_service

    await rescheduling_service.trigger_for_mutation(
        db,
        user_id,
        reason="progress_changed",
        trigger_label=f"logged {worked}m on '{task.title}'" if task else f"logged {worked}m focus session",
        pivot_at=now,
    )
    return FocusFinishOut(
        session=FocusSessionOut.model_validate(session),
        task=TaskOut.model_validate(task) if task else None,
        progress=ProgressRecordOut.model_validate(progress),
    )


async def update_note(
    db: AsyncSession, user_id: UUID, session_id: UUID, body: FocusNoteUpdate, *, expected_version: int | None = None
) -> FocusSession:
    session = await get_session_row(db, user_id, session_id)
    effective_version = expected_version if expected_version is not None else body.version
    if effective_version is not None and effective_version != session.version:
        raise AppError(
            409,
            "VERSION_CONFLICT",
            "This focus session changed elsewhere. Refresh and try again.",
            {"server_version": str(session.version)},
        )
    session.note = body.note
    session.version += 1
    task = await _task_for(db, user_id, session.task_id)
    if task is not None and body.note is not None:
        task.note = body.note
        task.version += 1
    await db.flush()
    return session


async def _task_for(db: AsyncSession, user_id: UUID, task_id: UUID | None) -> Task | None:
    if task_id is None:
        return None
    return (await db.execute(select(Task).where(Task.id == task_id, Task.user_id == user_id))).scalar_one_or_none()
