"""Background worker (B4, B12): claims Postgres `jobs` via `FOR UPDATE SKIP LOCKED`."""

import asyncio
import logging
import os
from datetime import datetime
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.config import get_settings
from app.core.context import job_id_var
from app.core.database import get_sessionmaker
from app.core.logging import configure_logging
from app.core.telemetry import app_metrics, init_sentry
from app.modules.ai import roadmap_service
from app.modules.ai.providers.router import ModelRouter, get_model_router
from app.modules.analytics import service as analytics_service
from app.modules.files.storage import PrivateStorageClient, get_storage_client
from app.modules.integrations import github_service, notion_service
from app.modules.integrations import service as integrations_service
from app.modules.integrations.providers.github.adapter import get_github_adapter
from app.modules.integrations.providers.google_calendar.adapter import get_google_calendar_adapter
from app.modules.integrations.providers.notion.adapter import get_notion_adapter
from app.modules.integrations.schemas import GoogleSyncIn
from app.modules.jobs import service as jobs_service
from app.modules.jobs.domain import SCHEDULE_STAGES
from app.modules.jobs.models import Job
from app.modules.rescheduling import service as rescheduling_service
from app.modules.scheduling import service as scheduling_service
from app.modules.timetable_import import service as timetable_service

log = logging.getLogger(__name__)


async def _execute_job(
    db: AsyncSession,
    job: Job,
    *,
    storage: PrivateStorageClient | None = None,
    ai_router: ModelRouter | None = None,
) -> dict[str, object]:
    payload = job.payload or {}
    if job.type == "timetable.extract":
        import_id = UUID(str(payload["import_id"]))
        return await timetable_service.extract_timetable_job(
            db,
            job.user_id,
            import_id,
            storage=storage or get_storage_client(),
            router=ai_router or get_model_router(),
        )
    if job.type == "roadmap.extract":
        return await roadmap_service.extract_roadmap_job(
            db,
            job.user_id,
            dict(payload),
            storage=storage or get_storage_client(),
            router=ai_router or get_model_router(),
        )
    if job.type == "calendar.sync":
        out_sync = await integrations_service.sync_google_calendar(
            db, job.user_id, GoogleSyncIn(), adapter=get_google_calendar_adapter()
        )
        return out_sync.model_dump(mode="json")
    if job.type == github_service.JOB_TYPE:
        return (await github_service.sync(db, job.user_id, adapter=get_github_adapter())).model_dump(mode="json")
    if job.type == notion_service.JOB_TYPE:
        out_import = await notion_service.run_import(db, job.user_id, dict(payload), adapter=get_notion_adapter())
        return out_import.model_dump(mode="json")
    if job.type == analytics_service.JOB_TYPE:
        days_updated = await analytics_service.aggregate_snapshots(db, job.user_id)
        return {"days_updated": days_updated}

    start_raw = payload.get("start")
    end_raw = payload.get("end")
    start = datetime.fromisoformat(start_raw) if isinstance(start_raw, str) else None
    end = datetime.fromisoformat(end_raw) if isinstance(end_raw, str) else None
    if job.type == "schedule.generate":
        reason = str(payload.get("reason", "onboarding"))
        out = await scheduling_service.generate_schedule(
            db,
            job.user_id,
            start=start,
            end=end,
            reason=reason,
        )
    elif job.type == "schedule.reschedule":
        reason = str(payload.get("reason", "system"))
        out = await rescheduling_service.reschedule(
            db,
            job.user_id,
            start=start,
            end=end,
            reason=reason,
        )
    else:
        raise ValueError(f"Unsupported job type: {job.type}")
    return {
        "schedule_run_id": str(out.schedule_run_id),
        "blocks_created": out.blocks_created,
        "blocks_updated": out.blocks_updated,
        "blocks_removed": out.blocks_removed,
        "planning_version": out.planning_version,
        "unscheduled_minutes": out.summary.unscheduled_minutes,
    }


async def process_one(
    sessionmaker: async_sessionmaker[AsyncSession],
    worker_id: str,
    *,
    job_id: UUID | None = None,
    storage: PrivateStorageClient | None = None,
    ai_router: ModelRouter | None = None,
) -> bool:
    """Claim and run at most one due queued job. Returns True if a job was processed."""
    async with sessionmaker.begin() as db:
        job = await jobs_service.claim_next(db, worker_id, job_id=job_id)
        if job is None:
            return False
        claimed_id = job.id
        job_type = job.type

    job_token = job_id_var.set(str(claimed_id))
    try:
        if job_type == "schedule.generate":
            # Step cleanly through UI generation stages so clients polling GET /jobs/{id} see progress.
            for stage in SCHEDULE_STAGES[:-1]:
                async with sessionmaker.begin() as db:
                    row = (await db.execute(select(Job).where(Job.id == claimed_id))).scalar_one()
                    await jobs_service.set_stage(db, row, stage)

        async with sessionmaker.begin() as db:
            row = (await db.execute(select(Job).where(Job.id == claimed_id))).scalar_one()
            result = await _execute_job(db, row, storage=storage, ai_router=ai_router)
            await jobs_service.mark_succeeded(db, row, result)
        app_metrics.record_job(job_type, succeeded=True)
    except Exception as exc:
        app_metrics.record_job(job_type, succeeded=False)
        log.exception("job failed", extra={"fields": {"job_id": str(claimed_id), "worker": worker_id}})
        async with sessionmaker.begin() as db:
            failed = (await db.execute(select(Job).where(Job.id == claimed_id))).scalar_one_or_none()
            if failed is not None:
                await jobs_service.mark_failed(db, failed, f"{type(exc).__name__}: {exc}")
    finally:
        job_id_var.reset(job_token)
    return True


async def process_job_in_background(
    job_id: UUID,
    *,
    storage: PrivateStorageClient | None = None,
    ai_router: ModelRouter | None = None,
) -> None:
    """In-process runner triggered after `POST /onboarding/complete` or `/timetable/import`."""
    await process_one(get_sessionmaker(), f"api-bg-{os.getpid()}", job_id=job_id, storage=storage, ai_router=ai_router)


async def run_worker(poll_seconds: float = 2.0, max_iterations: int | None = None) -> None:
    settings = get_settings()
    configure_logging(settings.log_level)
    init_sentry(settings.sentry_dsn, settings.app_env)
    sessionmaker = get_sessionmaker()
    worker_id = f"worker-{os.getpid()}"
    iterations = 0
    while max_iterations is None or iterations < max_iterations:
        iterations += 1
        did_work = await process_one(sessionmaker, worker_id)
        if iterations % 15 == 0:
            log.info("worker heartbeat", extra={"fields": {"worker": worker_id}})
        if not did_work:
            await asyncio.sleep(poll_seconds)


if __name__ == "__main__":
    asyncio.run(run_worker())
