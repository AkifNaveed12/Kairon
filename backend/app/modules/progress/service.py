from datetime import datetime
from typing import Any
from uuid import UUID

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.cache import app_cache
from app.core.errors import AppError
from app.modules.progress.domain import completion_rate
from app.modules.progress.models import ActivityRecord, ProgressRecord
from app.modules.progress.schemas import ActivityRecordOut, ProgressRecordOut, ProgressSummaryOut
from app.modules.tasks.models import Task
from app.shared.ownership import get_owned
from app.shared.pagination import PageParams, paginate


async def record_progress(
    db: AsyncSession,
    user_id: UUID,
    *,
    task_id: UUID | None,
    goal_id: UUID | None,
    planned_minutes: int,
    actual_minutes: int,
    remaining_minutes: int,
    status: str,
    schedule_block_id: UUID | None = None,
    focus_session_id: UUID | None = None,
    recorded_at: datetime | None = None,
) -> ProgressRecord:
    row = ProgressRecord(
        user_id=user_id,
        task_id=task_id,
        goal_id=goal_id,
        schedule_block_id=schedule_block_id,
        focus_session_id=focus_session_id,
        planned_minutes=planned_minutes,
        actual_minutes=actual_minutes,
        remaining_minutes=remaining_minutes,
        status=status,
    )
    if recorded_at is not None:
        row.recorded_at = recorded_at
    db.add(row)
    await db.flush()
    app_cache.invalidate_user(user_id, "analytics_overview")
    return row


async def record_activity(
    db: AsyncSession,
    user_id: UUID,
    activity_type: str,
    *,
    task_id: UUID | None = None,
    goal_id: UUID | None = None,
    metadata: dict[str, Any] | None = None,
) -> ActivityRecord:
    row = ActivityRecord(
        user_id=user_id,
        task_id=task_id,
        goal_id=goal_id,
        activity_type=activity_type,
        metadata_=metadata or {},
    )
    db.add(row)
    await db.flush()
    app_cache.invalidate_user(user_id, "analytics_overview")
    return row


async def list_task_progress(db: AsyncSession, user_id: UUID, task_id: UUID, params: PageParams) -> dict[str, Any]:
    await get_owned(db, Task, task_id, user_id, "TASK_NOT_FOUND")
    query = (
        select(ProgressRecord)
        .where(ProgressRecord.user_id == user_id, ProgressRecord.task_id == task_id)
        .order_by(ProgressRecord.recorded_at.desc(), ProgressRecord.id)
    )
    result = await paginate(db, query, params)
    result["items"] = [ProgressRecordOut.model_validate(r) for r in result["items"]]
    return result


async def get_progress_summary(
    db: AsyncSession,
    user_id: UUID,
    *,
    start: datetime | None = None,
    end: datetime | None = None,
    goal_id: UUID | None = None,
) -> ProgressSummaryOut:
    if start is not None and end is not None and start > end:
        raise AppError(422, "VALIDATION_ERROR", "Request validation failed.", {"end": "Must be after start."})
    query = select(
        func.coalesce(func.sum(ProgressRecord.planned_minutes), 0),
        func.coalesce(func.sum(ProgressRecord.actual_minutes), 0),
        func.count().filter(ProgressRecord.status == "completed"),
        func.count().filter(ProgressRecord.status.in_(("missed", "skipped"))),
    ).where(ProgressRecord.user_id == user_id)
    if start is not None:
        query = query.where(ProgressRecord.recorded_at >= start)
    if end is not None:
        query = query.where(ProgressRecord.recorded_at <= end)
    if goal_id is not None:
        query = query.where(ProgressRecord.goal_id == goal_id)
    planned, actual, completed, missed = (await db.execute(query)).one()
    return ProgressSummaryOut(
        planned_minutes=planned,
        actual_minutes=actual,
        completion_rate=completion_rate(planned, actual),
        tasks_completed=completed,
        tasks_missed=missed,
    )


async def list_activity(
    db: AsyncSession,
    user_id: UUID,
    params: PageParams,
    *,
    start: datetime | None = None,
    end: datetime | None = None,
    task_id: UUID | None = None,
    activity_type: str | None = None,
) -> dict[str, Any]:
    if start is not None and end is not None and start > end:
        raise AppError(422, "VALIDATION_ERROR", "Request validation failed.", {"end": "Must be after start."})
    query = select(ActivityRecord).where(ActivityRecord.user_id == user_id)
    if start is not None:
        query = query.where(ActivityRecord.created_at >= start)
    if end is not None:
        query = query.where(ActivityRecord.created_at <= end)
    if task_id is not None:
        query = query.where(ActivityRecord.task_id == task_id)
    if activity_type is not None:
        query = query.where(ActivityRecord.activity_type == activity_type)
    result = await paginate(db, query.order_by(ActivityRecord.created_at.desc(), ActivityRecord.id), params)
    result["items"] = [ActivityRecordOut.model_validate(r) for r in result["items"]]
    return result
