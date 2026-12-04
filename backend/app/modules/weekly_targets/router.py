from datetime import date
from typing import Any
from uuid import UUID

from fastapi import APIRouter, Depends, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.weekly_targets import service
from app.modules.weekly_targets.schemas import TargetCreate, TargetOut, TargetUpdate
from app.shared.pagination import PageParams, page_params

router = APIRouter(prefix="/weekly-targets", tags=["weekly-targets"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("")
async def list_targets(
    week_start: date | None = None,
    goal_id: UUID | None = None,
    params: PageParams = Depends(page_params),
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> dict[str, Any]:
    """`week_start` may be any day of the week; it's normalized to that week's Monday."""
    return await service.list_targets(db, user.id, params, week_start, goal_id)


@router.post("", status_code=201)
async def create_target(body: TargetCreate, user: CurrentUser = Writes, db: AsyncSession = Db) -> TargetOut:
    return await service.create_target(db, user.id, body)


@router.get("/{target_id}")
async def get_target(target_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> TargetOut:
    return await service.get_target(db, user.id, target_id)


@router.patch("/{target_id}")
async def update_target(
    target_id: UUID, body: TargetUpdate, user: CurrentUser = Writes, db: AsyncSession = Db
) -> TargetOut:
    return await service.update_target(db, user.id, target_id, body)


@router.delete("/{target_id}", status_code=204)
async def delete_target(target_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> Response:
    await service.delete_target(db, user.id, target_id)
    return Response(status_code=204)
