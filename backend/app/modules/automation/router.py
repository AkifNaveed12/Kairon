"""`/internal/*` — called by n8n only (planning.md §32). Never by the app: the token is server-side only."""

import hmac
from typing import Any
from uuid import UUID

from fastapi import APIRouter, Depends, Header, Query, Request
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.database import get_session
from app.core.errors import AppError
from app.core.rate_limit import check_rate
from app.core.telemetry import app_metrics
from app.modules.automation.service import Trigger, run_trigger
from app.modules.jobs import service as jobs_service
from app.modules.jobs.schemas import DeadJobOut, JobOut, JobQueueStatsOut

router = APIRouter(prefix="/internal", tags=["internal"], include_in_schema=False)


async def internal_caller(request: Request, authorization: str | None = Header(default=None)) -> None:
    expected = get_settings().internal_api_token
    if not expected:
        raise AppError(404, "NOT_FOUND", "Not found.")  # disabled: look like any unknown route
    scheme, _, token = (authorization or "").partition(" ")
    if scheme.lower() != "bearer" or not hmac.compare_digest(token.encode(), expected.encode()):
        raise AppError(401, "AUTH_INVALID", "Invalid internal token.")
    check_rate("internal", request.client.host if request.client else "n8n")


class TriggerIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    # The n8n run slot, e.g. "2026-12-05T10" for an hourly trigger. Same slot twice = no new jobs.
    run_key: str = Field(min_length=1, max_length=64, pattern=r"^[A-Za-z0-9:._-]+$")


class TriggerOut(BaseModel):
    trigger: str
    enqueued: int
    skipped: int


@router.post("/triggers/{trigger}", response_model=TriggerOut, dependencies=[Depends(internal_caller)])
async def fire_trigger(trigger: Trigger, body: TriggerIn, db: AsyncSession = Depends(get_session)) -> TriggerOut:
    enqueued, skipped = await run_trigger(db, trigger, body.run_key)
    return TriggerOut(trigger=trigger, enqueued=enqueued, skipped=skipped)


@router.get("/metrics", dependencies=[Depends(internal_caller)])
async def internal_metrics() -> dict[str, Any]:
    return app_metrics.snapshot()


@router.get("/jobs/stats", response_model=JobQueueStatsOut, dependencies=[Depends(internal_caller)])
async def internal_job_stats(db: AsyncSession = Depends(get_session)) -> JobQueueStatsOut:
    by_pool, expired = await jobs_service.job_queue_stats(db)
    return JobQueueStatsOut(by_pool=by_pool, expired_leases=expired)


@router.get("/jobs/dead", response_model=list[DeadJobOut], dependencies=[Depends(internal_caller)])
async def internal_dead_jobs(
    pool: str | None = Query(default=None),
    limit: int = Query(default=50, ge=1, le=200),
    db: AsyncSession = Depends(get_session),
) -> list[DeadJobOut]:
    rows = await jobs_service.list_dead_jobs(db, pool=pool, limit=limit)
    return [DeadJobOut.model_validate(r) for r in rows]


@router.post("/jobs/{job_id}/requeue", response_model=JobOut, dependencies=[Depends(internal_caller)])
async def internal_requeue_dead_job(job_id: UUID, db: AsyncSession = Depends(get_session)) -> JobOut:
    job = await jobs_service.requeue_dead_job(db, job_id)
    return JobOut.model_validate(job)
