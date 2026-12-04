from datetime import date
from typing import Any
from uuid import UUID
from zoneinfo import ZoneInfo

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.modules.goals import service as goals_service
from app.modules.profile import service as profile_service
from app.modules.progress.models import ProgressRecord
from app.modules.roadmaps.models import Roadmap, RoadmapItem
from app.modules.weekly_targets.domain import current_week, monday, percent, week_bounds
from app.modules.weekly_targets.models import WeeklyTarget
from app.modules.weekly_targets.schemas import TargetCreate, TargetOut, TargetUpdate
from app.shared.ownership import apply_changes, get_owned
from app.shared.pagination import PageParams

NOT_FOUND = "WEEKLY_TARGET_NOT_FOUND"


async def _tz(db: AsyncSession, user_id: UUID) -> ZoneInfo:
    return ZoneInfo((await profile_service.get_profile(db, user_id)).timezone)


async def _completed(db: AsyncSession, t: WeeklyTarget, tz: ZoneInfo) -> int:
    """Real completed work in the target's week across `items`, `minutes`, and `sessions`."""
    start, end = week_bounds(t.week_start, tz)
    if t.metric == "items":
        query = (
            select(func.count())
            .select_from(RoadmapItem)
            .join(Roadmap, Roadmap.id == RoadmapItem.roadmap_id)
            .where(
                Roadmap.goal_id == t.goal_id,
                RoadmapItem.user_id == t.user_id,
                RoadmapItem.status == "completed",
                RoadmapItem.completed_at >= start,
                RoadmapItem.completed_at < end,
            )
        )
        return (await db.execute(query)).scalar_one()
    filters = (
        ProgressRecord.goal_id == t.goal_id,
        ProgressRecord.user_id == t.user_id,
        ProgressRecord.status.in_(("completed", "partial")),
        ProgressRecord.recorded_at >= start,
        ProgressRecord.recorded_at < end,
    )
    if t.metric == "minutes":
        return (
            await db.execute(select(func.coalesce(func.sum(ProgressRecord.actual_minutes), 0)).where(*filters))
        ).scalar_one()
    return (await db.execute(select(func.count()).select_from(ProgressRecord).where(*filters))).scalar_one()


async def _out(db: AsyncSession, t: WeeklyTarget, tz: ZoneInfo) -> TargetOut:
    done = await _completed(db, t, tz)
    return TargetOut(
        id=t.id,
        goal_id=t.goal_id,
        week_start=t.week_start,
        metric=t.metric,
        target_value=t.target_value,
        completed_value=done,
        progress_percent=percent(done, t.target_value),
        version=t.version,
        created_at=t.created_at,
        updated_at=t.updated_at,
    )


async def list_targets(
    db: AsyncSession, user_id: UUID, params: PageParams, week_start: date | None, goal_id: UUID | None
) -> dict[str, Any]:
    tz = await _tz(db, user_id)
    query = select(WeeklyTarget).where(WeeklyTarget.user_id == user_id)
    if week_start is not None:
        query = query.where(WeeklyTarget.week_start == monday(week_start))
    if goal_id is not None:
        query = query.where(WeeklyTarget.goal_id == goal_id)
    total = (await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one()
    rows = (
        await db.execute(
            query.order_by(WeeklyTarget.week_start.desc(), WeeklyTarget.created_at, WeeklyTarget.id)
            .limit(params.limit)
            .offset((params.page - 1) * params.limit)
        )
    ).scalars()
    return {
        "items": [await _out(db, t, tz) for t in rows],
        "pagination": {
            "page": params.page,
            "limit": params.limit,
            "total": total,
            "has_next": params.page * params.limit < total,
        },
    }


async def get_target(db: AsyncSession, user_id: UUID, target_id: UUID) -> TargetOut:
    target = await get_owned(db, WeeklyTarget, target_id, user_id, NOT_FOUND)
    return await _out(db, target, await _tz(db, user_id))


async def create_target(db: AsyncSession, user_id: UUID, body: TargetCreate) -> TargetOut:
    await goals_service.get_goal(db, user_id, body.goal_id)  # the goal must be the caller's
    tz = await _tz(db, user_id)
    week = monday(body.week_start) if body.week_start else current_week(tz)
    target = WeeklyTarget(
        user_id=user_id, goal_id=body.goal_id, week_start=week, metric=body.metric, target_value=body.target_value
    )
    db.add(target)
    await db.flush()  # duplicate (goal, week, metric) → IntegrityError → 409 CONFLICT
    return await _out(db, target, tz)


async def update_target(db: AsyncSession, user_id: UUID, target_id: UUID, body: TargetUpdate) -> TargetOut:
    target = await get_owned(db, WeeklyTarget, target_id, user_id, NOT_FOUND)
    if body.version is not None and body.version != target.version:
        raise AppError(409, "VERSION_CONFLICT", "This target changed elsewhere. Refresh and try again.")
    apply_changes(target, {"target_value": body.target_value})
    target.version += 1
    await db.flush()
    return await _out(db, target, await _tz(db, user_id))


async def delete_target(db: AsyncSession, user_id: UUID, target_id: UUID) -> None:
    await db.delete(await get_owned(db, WeeklyTarget, target_id, user_id, NOT_FOUND))
