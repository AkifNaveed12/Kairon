from datetime import datetime
from uuid import UUID

from fastapi import APIRouter, Body, Depends, Header, Query
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.rescheduling import service
from app.modules.rescheduling.schemas import (
    BlockCompleteIn,
    BlockCompleteOut,
    BlockMissIn,
    BlockMissOut,
    BlockPartialIn,
    BlockPartialOut,
    RescheduleIn,
    ScheduleBlockUpdate,
    ScheduleChangesOut,
)
from app.modules.scheduling.models import ScheduleBlock
from app.modules.scheduling.schemas import ScheduleBlockOut, ScheduleGenerateOut

router = APIRouter(prefix="/schedule", tags=["schedule"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.post("/reschedule")
async def reschedule_plan(
    body: RescheduleIn = Body(default_factory=RescheduleIn),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> ScheduleGenerateOut:
    return await service.reschedule(
        db,
        user.id,
        start=body.start,
        end=body.end,
        task_id=body.task_id,
        reason=body.reason,
        expected_planning_version=body.expected_planning_version,
        idempotency_key=idempotency_key,
    )


@router.get("/changes")
async def get_schedule_changes(
    since: datetime | None = None,
    run_id: UUID | None = None,
    limit: int = Query(default=50, ge=1, le=200),
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> ScheduleChangesOut:
    return await service.list_changes(db, user.id, since=since, run_id=run_id, limit=limit)


@router.patch("/blocks/{block_id}", response_model=ScheduleBlockOut)
async def patch_schedule_block(
    block_id: UUID,
    body: ScheduleBlockUpdate,
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> ScheduleBlock:
    return await service.update_block(db, user.id, block_id, body)


@router.post("/blocks/{block_id}/complete")
async def complete_schedule_block(
    block_id: UUID,
    body: BlockCompleteIn = Body(default_factory=BlockCompleteIn),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> BlockCompleteOut:
    return await service.complete_block(db, user.id, block_id, body)


@router.post("/blocks/{block_id}/miss")
async def miss_schedule_block(
    block_id: UUID,
    body: BlockMissIn = Body(default_factory=BlockMissIn),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> BlockMissOut:
    return await service.miss_block(db, user.id, block_id, body)


@router.post("/blocks/{block_id}/partial")
async def partial_schedule_block(
    block_id: UUID,
    body: BlockPartialIn,
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> BlockPartialOut:
    return await service.partial_block(db, user.id, block_id, body)
