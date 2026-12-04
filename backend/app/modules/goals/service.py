from datetime import UTC, datetime
from typing import Any
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.modules.goals.domain import can_transition
from app.modules.goals.models import Goal
from app.modules.goals.schemas import GoalCreate, GoalUpdate
from app.shared.ownership import apply_changes, get_owned
from app.shared.pagination import PageParams, paginate

NOT_FOUND = "GOAL_NOT_FOUND"


async def list_goals(db: AsyncSession, user_id: UUID, params: PageParams, status: list[str] | None) -> dict[str, Any]:
    query = select(Goal).where(Goal.user_id == user_id)
    # Archived goals are hidden unless asked for explicitly.
    query = query.where(Goal.status.in_(status)) if status else query.where(Goal.status != "archived")
    return await paginate(db, query.order_by(Goal.created_at.desc(), Goal.id), params)


async def get_goal(db: AsyncSession, user_id: UUID, goal_id: UUID) -> Goal:
    return await get_owned(db, Goal, goal_id, user_id, NOT_FOUND)


async def create_goal(db: AsyncSession, user_id: UUID, body: GoalCreate) -> Goal:
    goal = Goal(user_id=user_id, **body.model_dump())
    db.add(goal)
    await db.flush()
    return goal


async def update_goal(db: AsyncSession, user_id: UUID, goal_id: UUID, body: GoalUpdate) -> Goal:
    goal = await get_goal(db, user_id, goal_id)
    changes = body.model_dump(exclude_unset=True)
    version = changes.pop("version", None)
    if version is not None and version != goal.version:
        raise AppError(409, "VERSION_CONFLICT", "This goal changed elsewhere. Refresh and try again.")
    for key in ("title", "priority", "status"):
        if key in changes and changes[key] is None:
            raise AppError(422, "VALIDATION_ERROR", "Request validation failed.", {key: "Cannot be null."})
    if "status" in changes:
        new = changes["status"]
        if not can_transition(goal.status, new):
            raise AppError(
                409, "INVALID_STATUS_TRANSITION", f"A {goal.status} goal can't become {new}.", {"status": new}
            )
        if new != goal.status:
            changes["completed_at"] = datetime.now(UTC) if new == "completed" else None
    apply_changes(goal, changes)
    goal.version += 1
    await db.flush()
    return goal


async def delete_goal(db: AsyncSession, user_id: UUID, goal_id: UUID) -> None:
    await db.delete(await get_goal(db, user_id, goal_id))
