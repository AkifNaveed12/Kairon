from datetime import datetime
from typing import Any
from uuid import UUID

from fastapi import APIRouter, Body, Depends, Header, Request
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.scheduling import service
from app.modules.scheduling.models import ScheduleRun
from app.modules.scheduling.schemas import (
    BlockVersionIn,
    ScheduleBlockOut,
    ScheduleGenerateIn,
    ScheduleGenerateOut,
    ScheduleOut,
    ScheduleRunOut,
)
from app.shared.sync import resolve_expected_version, run_idempotent

router = APIRouter(prefix="/schedule", tags=["schedule"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("")
async def get_schedule(
    start: datetime,
    end: datetime,
    updated_since: datetime | None = None,
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> ScheduleOut:
    return await service.get_schedule(db, user.id, start, end, updated_since=updated_since)


@router.get("/today")
async def get_today_schedule(
    updated_since: datetime | None = None,
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> ScheduleOut:
    return await service.get_today_schedule(db, user.id, updated_since=updated_since)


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
    request: Request,
    body: BlockVersionIn | None = Body(default=None),
    if_match: str | None = Header(default=None, alias="If-Match"),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    expected = resolve_expected_version(body.version if body else None, if_match)
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="POST",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True) if body else {},
        status_code=200,
        fn=lambda: service.set_block_locked(
            db,
            user.id,
            block_id,
            locked=True,
            version=expected,
            expected_planning_version=body.expected_planning_version if body else None,
        ),
        serialize=lambda b: ScheduleBlockOut.model_validate(b).model_dump(mode="json"),
    )


@router.post("/blocks/{block_id}/unlock", response_model=ScheduleBlockOut)
async def unlock_block(
    block_id: UUID,
    request: Request,
    body: BlockVersionIn | None = Body(default=None),
    if_match: str | None = Header(default=None, alias="If-Match"),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    expected = resolve_expected_version(body.version if body else None, if_match)
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="POST",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True) if body else {},
        status_code=200,
        fn=lambda: service.set_block_locked(
            db,
            user.id,
            block_id,
            locked=False,
            version=expected,
            expected_planning_version=body.expected_planning_version if body else None,
        ),
        serialize=lambda b: ScheduleBlockOut.model_validate(b).model_dump(mode="json"),
    )
