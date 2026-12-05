from datetime import UTC, datetime, timedelta
from typing import Any
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.modules.jobs.domain import backoff_seconds
from app.modules.jobs.models import Job
from app.shared.ownership import get_owned

NOT_FOUND = "JOB_NOT_FOUND"


async def enqueue(
    db: AsyncSession,
    user_id: UUID,
    job_type: str,
    payload: dict[str, Any],
    *,
    stage: str | None = None,
    idempotency_key: str | None = None,
) -> Job:
    """Enqueue a job idempotently when `idempotency_key` is supplied."""
    if idempotency_key is not None:
        existing = (
            await db.execute(select(Job).where(Job.user_id == user_id, Job.idempotency_key == idempotency_key))
        ).scalar_one_or_none()
        if existing is not None:
            return existing
    job = Job(
        user_id=user_id,
        type=job_type,
        status="queued",
        stage=stage,
        payload=payload,
        idempotency_key=idempotency_key,
    )
    db.add(job)
    await db.flush()
    return job


async def get_job(db: AsyncSession, user_id: UUID, job_id: UUID) -> Job:
    return await get_owned(db, Job, job_id, user_id, NOT_FOUND)


async def claim_next(db: AsyncSession, worker_id: str, *, job_id: UUID | None = None) -> Job | None:
    """Claim one due queued job via `FOR UPDATE SKIP LOCKED`."""
    now = datetime.now(UTC)
    query = (
        select(Job)
        .where(Job.status == "queued", Job.run_after <= now)
        .order_by(Job.run_after, Job.created_at)
        .with_for_update(skip_locked=True)
        .limit(1)
    )
    if job_id is not None:
        query = query.where(Job.id == job_id)
    job = (await db.execute(query)).scalar_one_or_none()
    if job is None:
        return None
    job.status = "running"
    job.attempts += 1
    job.locked_at = now
    job.locked_by = worker_id
    await db.flush()
    return job


async def set_stage(db: AsyncSession, job: Job, stage: str) -> None:
    job.stage = stage
    job.locked_at = datetime.now(UTC)
    await db.flush()


async def mark_succeeded(db: AsyncSession, job: Job, result: dict[str, Any]) -> None:
    job.status = "succeeded"
    job.stage = "plan"
    job.result = result
    job.error = None
    job.locked_at = None
    job.locked_by = None
    await db.flush()


async def mark_failed(db: AsyncSession, job: Job, error: str) -> None:
    job.error = error[:1000]
    job.locked_at = None
    job.locked_by = None
    if job.attempts >= job.max_attempts:
        job.status = "dead"
    else:
        job.status = "queued"
        job.run_after = datetime.now(UTC) + timedelta(seconds=backoff_seconds(job.attempts))
    await db.flush()
