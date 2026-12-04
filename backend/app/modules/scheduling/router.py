from datetime import datetime
from uuid import UUID

from fastapi import APIRouter, Body, Depends, Header
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.scheduling import service
from app.modules.scheduling.models import ScheduleBlock, ScheduleRun
from app.modules.scheduling.schemas import (
    BlockVersionIn,
    ScheduleBlockOut,
    ScheduleGenerateIn,
    ScheduleGenerateOut,
    ScheduleOut,
    ScheduleRunOut,
)

router = APIRouter(prefix="/schedule", tags=["schedule"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("")
async def get_schedule(start: datetime, end: datetime, user: CurrentUser = Reads, db: AsyncSession = Db) -> ScheduleOut:
    return await service.get_schedule(db, user.id, start, end)


@router.post("/generate")
async def generate_schedule(
    body: ScheduleGenerateIn = Body(default_factory=ScheduleGenerateIn),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> ScheduleGenerateOut:
    return await service.generate_schedule(
        db, user.id, start=body.start, end=body.end, reason=body.reason, idempotency_key=idempotency_key
    )


@router.get("/runs/{run_id}", response_model=ScheduleRunOut)
async def get_schedule_run(run_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> ScheduleRun:
    return await service.get_run(db, user.id, run_id)


@router.post("/blocks/{block_id}/lock", response_model=ScheduleBlockOut)
async def lock_block(
    block_id: UUID,
    body: BlockVersionIn | None = Body(default=None),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> ScheduleBlock:
    return await service.set_block_locked(
        db,
        user.id,
        block_id,
        locked=True,
        version=body.version if body else None,
        expected_planning_version=body.expected_planning_version if body else None,
    )


@router.post("/blocks/{block_id}/unlock", response_model=ScheduleBlockOut)
async def unlock_block(
    block_id: UUID,
    body: BlockVersionIn | None = Body(default=None),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> ScheduleBlock:
    return await service.set_block_locked(
        db,
        user.id,
        block_id,
        locked=False,
        version=body.version if body else None,
        expected_planning_version=body.expected_planning_version if body else None,
    )
