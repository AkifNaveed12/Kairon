from datetime import UTC, datetime, timedelta
from typing import Any
from uuid import UUID

from sqlalchemy import func, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.errors import AppError
from app.core.telemetry import app_metrics
from app.modules.jobs.domain import backoff_seconds, pool_for_job_type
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
    max_queued: int | None = None,
) -> Job:
    """Enqueue a job idempotently with pool routing and per-pool backpressure."""
    if idempotency_key is not None:
        existing = (
            await db.execute(select(Job).where(Job.user_id == user_id, Job.idempotency_key == idempotency_key))
        ).scalar_one_or_none()
        if existing is not None:
            return existing

    pool = pool_for_job_type(job_type)
    limit = get_settings().job_max_queued_per_pool if max_queued is None else max_queued
    if limit > 0:
        queued_count = (
            await db.execute(select(func.count()).select_from(Job).where(Job.pool == pool, Job.status == "queued"))
        ).scalar_one()
        if int(queued_count) >= limit:
            app_metrics.record_job_backpressure(pool)
            raise AppError(
                503,
                "QUEUE_OVERLOADED",
                f"Job queue '{pool}' is temporarily busy. Try again shortly.",
                headers={"Retry-After": "30"},
            )

    job = Job(
        user_id=user_id,
        type=job_type,
        pool=pool,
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


async def claim_next(
    db: AsyncSession,
    worker_id: str,
    *,
    job_id: UUID | None = None,
    pools: tuple[str, ...] | None = None,
    lease_seconds: int | None = None,
) -> Job | None:
    """Claim one due queued job via `FOR UPDATE SKIP LOCKED`, acquiring a worker lease."""
    now = datetime.now(UTC)
    lease = lease_seconds if lease_seconds is not None else get_settings().job_lease_seconds
    query = (
        select(Job)
        .where(Job.status == "queued", Job.run_after <= now)
        .order_by(Job.run_after, Job.created_at)
        .with_for_update(skip_locked=True)
        .limit(1)
    )
    if pools:
        query = query.where(Job.pool.in_(pools))
    if job_id is not None:
        query = query.where(Job.id == job_id)
    job = (await db.execute(query)).scalar_one_or_none()
    if job is None:
        return None
    job.status = "running"
    job.attempts += 1
    job.locked_at = now
    job.locked_by = worker_id
    job.heartbeat_at = now
    job.lease_expires_at = now + timedelta(seconds=lease)
    await db.flush()
    return job


async def renew_heartbeat(
    db: AsyncSession,
    job_id: UUID,
    worker_id: str,
    *,
    lease_seconds: int | None = None,
) -> bool:
    """Extend an active worker lease while the job is still owned by `worker_id`."""
    now = datetime.now(UTC)
    lease = lease_seconds if lease_seconds is not None else get_settings().job_lease_seconds
    stmt = (
        update(Job)
        .where(Job.id == job_id, Job.status == "running", Job.locked_by == worker_id)
        .values(heartbeat_at=now, lease_expires_at=now + timedelta(seconds=lease))
        .returning(Job.id)
    )
    return (await db.execute(stmt)).scalar_one_or_none() is not None


async def recover_stale_jobs(
    db: AsyncSession,
    *,
    pools: tuple[str, ...] | None = None,
    limit: int = 50,
) -> tuple[int, int]:
    """Reclaim running jobs whose lease expired (requeue or dead-letter). Returns `(requeued, dead)`."""
    now = datetime.now(UTC)
    query = (
        select(Job)
        .where(Job.status == "running", Job.lease_expires_at.is_not(None), Job.lease_expires_at < now)
        .order_by(Job.lease_expires_at)
        .with_for_update(skip_locked=True)
        .limit(limit)
    )
    if pools:
        query = query.where(Job.pool.in_(pools))
    stale = list((await db.execute(query)).scalars())
    requeued = 0
    dead = 0
    for job in stale:
        await mark_failed(db, job, "WorkerLeaseExpired: worker lease expired before completion")
        if job.status == "dead":
            dead += 1
        else:
            requeued += 1
    if stale:
        app_metrics.record_job_recovery(len(stale))
    return requeued, dead


async def set_stage(db: AsyncSession, job: Job, stage: str, *, lease_seconds: int | None = None) -> None:
    now = datetime.now(UTC)
    lease = lease_seconds if lease_seconds is not None else get_settings().job_lease_seconds
    job.stage = stage
    job.locked_at = now
    job.heartbeat_at = now
    job.lease_expires_at = now + timedelta(seconds=lease)
    await db.flush()


async def mark_succeeded(db: AsyncSession, job: Job, result: dict[str, Any]) -> None:
    job.status = "succeeded"
    job.stage = "plan"
    job.result = result
    job.error = None
    job.locked_at = None
    job.locked_by = None
    job.heartbeat_at = None
    job.lease_expires_at = None
    await db.flush()


async def mark_failed(db: AsyncSession, job: Job, error: str, *, permanent: bool = False) -> None:
    job.error = error[:1000]
    job.locked_at = None
    job.locked_by = None
    job.heartbeat_at = None
    job.lease_expires_at = None
    if permanent or job.attempts >= job.max_attempts:
        job.status = "dead"
    else:
        job.status = "queued"
        job.run_after = datetime.now(UTC) + timedelta(seconds=backoff_seconds(job.attempts))
    await db.flush()


async def list_dead_jobs(db: AsyncSession, *, pool: str | None = None, limit: int = 50) -> list[Job]:
    """Return dead-lettered jobs newest first for operator inspection."""
    query = select(Job).where(Job.status == "dead").order_by(Job.created_at.desc()).limit(limit)
    if pool is not None:
        query = query.where(Job.pool == pool)
    return list((await db.execute(query)).scalars())


async def requeue_dead_job(db: AsyncSession, job_id: UUID) -> Job:
    """Reset a dead-lettered job back to `queued` with a fresh attempt budget."""
    job = (await db.execute(select(Job).where(Job.id == job_id).with_for_update())).scalar_one_or_none()
    if job is None:
        raise AppError(404, NOT_FOUND, "Job not found.")
    if job.status != "dead":
        raise AppError(409, "JOB_NOT_DEAD", f"Job cannot be requeued from status '{job.status}'.")
    job.status = "queued"
    job.attempts = 0
    job.error = None
    job.run_after = datetime.now(UTC)
    job.locked_at = None
    job.locked_by = None
    job.heartbeat_at = None
    job.lease_expires_at = None
    await db.flush()
    return job


async def job_queue_stats(db: AsyncSession) -> tuple[dict[str, dict[str, int]], int]:
    """Return job counts grouped by pool and status plus count of currently expired leases."""
    rows = (await db.execute(select(Job.pool, Job.status, func.count()).group_by(Job.pool, Job.status))).all()
    by_pool: dict[str, dict[str, int]] = {}
    for pool_name, status_name, count in rows:
        bucket = by_pool.setdefault(str(pool_name), {})
        bucket[str(status_name)] = int(count)
    now = datetime.now(UTC)
    expired = (
        await db.execute(
            select(func.count())
            .select_from(Job)
            .where(Job.status == "running", Job.lease_expires_at.is_not(None), Job.lease_expires_at < now)
        )
    ).scalar_one()
    return by_pool, int(expired)
