from typing import Any
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.goals import service
from app.modules.goals.models import Goal
from app.modules.goals.schemas import GoalCreate, GoalOut, GoalUpdate, Status
from app.shared.pagination import PageParams, page_params

router = APIRouter(prefix="/goals", tags=["goals"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("")
async def list_goals(
    status: list[Status] | None = Query(None),
    params: PageParams = Depends(page_params),
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> dict[str, Any]:
    """Newest first; archived goals only when `status=archived` is requested."""
    page = await service.list_goals(db, user.id, params, list(status) if status else None)
    page["items"] = [GoalOut.model_validate(g) for g in page["items"]]
    return page


@router.post("", status_code=201, response_model=GoalOut)
async def create_goal(body: GoalCreate, user: CurrentUser = Writes, db: AsyncSession = Db) -> Goal:
    return await service.create_goal(db, user.id, body)


@router.get("/{goal_id}", response_model=GoalOut)
async def get_goal(goal_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> Goal:
    return await service.get_goal(db, user.id, goal_id)


@router.patch("/{goal_id}", response_model=GoalOut)
async def update_goal(goal_id: UUID, body: GoalUpdate, user: CurrentUser = Writes, db: AsyncSession = Db) -> Goal:
    return await service.update_goal(db, user.id, goal_id, body)


@router.delete("/{goal_id}", status_code=204)
async def delete_goal(goal_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> Response:
    await service.delete_goal(db, user.id, goal_id)
    return Response(status_code=204)
