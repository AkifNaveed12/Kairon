from datetime import datetime
from typing import Any
from uuid import UUID

from fastapi import APIRouter, Body, Depends, Header, Query, Request
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.rescheduling import service
from app.modules.rescheduling.schemas import (
    BlockCompleteIn,
    BlockMissIn,
    BlockPartialIn,
    CatchUpOut,
    RescheduleIn,
    ScheduleBlockUpdate,
    ScheduleChangesOut,
)
from app.modules.scheduling.schemas import ScheduleBlockOut, ScheduleGenerateOut
from app.shared.sync import resolve_expected_version, run_idempotent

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


@router.post("/catch-up", response_model=CatchUpOut)
async def catch_up(user: CurrentUser = Writes, db: AsyncSession = Db) -> CatchUpOut:
    """Folds sessions that ended without being done (last 14 days) back into the plan; safe on every app open."""
    return await service.catch_up_missed(db, user.id)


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
    request: Request,
    if_match: str | None = Header(default=None, alias="If-Match"),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    expected = resolve_expected_version(body.version, if_match)
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="PATCH",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=200,
        fn=lambda: service.update_block(db, user.id, block_id, body, expected_version=expected),
        serialize=lambda b: ScheduleBlockOut.model_validate(b).model_dump(mode="json"),
    )


@router.post("/blocks/{block_id}/complete")
async def complete_schedule_block(
    block_id: UUID,
    request: Request,
    body: BlockCompleteIn = Body(default_factory=BlockCompleteIn),
    if_match: str | None = Header(default=None, alias="If-Match"),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    expected = resolve_expected_version(body.version, if_match)
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="POST",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=200,
        fn=lambda: service.complete_block(db, user.id, block_id, body, expected_version=expected),
    )


@router.post("/blocks/{block_id}/miss")
async def miss_schedule_block(
    block_id: UUID,
    request: Request,
    body: BlockMissIn = Body(default_factory=BlockMissIn),
    if_match: str | None = Header(default=None, alias="If-Match"),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    expected = resolve_expected_version(body.version, if_match)
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="POST",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=200,
        fn=lambda: service.miss_block(db, user.id, block_id, body, expected_version=expected),
    )


@router.post("/blocks/{block_id}/partial")
async def partial_schedule_block(
    block_id: UUID,
    body: BlockPartialIn,
    request: Request,
    if_match: str | None = Header(default=None, alias="If-Match"),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    expected = resolve_expected_version(body.version, if_match)
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="POST",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=200,
        fn=lambda: service.partial_block(db, user.id, block_id, body, expected_version=expected),
    )
