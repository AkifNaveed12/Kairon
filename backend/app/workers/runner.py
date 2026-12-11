"""Background worker (B4, B12, Phase 26): claims Postgres `jobs` by pool with leases & provider caps."""

import argparse
import asyncio
import logging
import os
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager
from datetime import datetime
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.config import get_settings
from app.core.context import job_id_var
from app.core.database import get_sessionmaker
from app.core.errors import AppError
from app.core.logging import configure_logging
from app.core.telemetry import app_metrics, init_sentry
from app.modules.ai import roadmap_service
from app.modules.ai.providers.base import ProviderError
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
from app.modules.jobs.domain import (
    INTERACTIVE_JOB_TYPES,
    JOB_POOLS,
    SCHEDULE_STAGES,
    is_permanent_failure,
    provider_for_job_type,
)
from app.modules.jobs.models import Job
from app.modules.rescheduling import service as rescheduling_service
from app.modules.resources import importer as resources_importer
from app.modules.scheduling import service as scheduling_service
from app.modules.timetable_import import service as timetable_service

log = logging.getLogger(__name__)


def parse_pools(raw: str | None) -> tuple[str, ...] | None:
    """Parse a comma-separated worker pool filter (`all` or blank runs every pool)."""
    if not raw or raw.strip().lower() in {"", "all", "*"}:
        return None
    selected: list[str] = []
    for item in raw.split(","):
        name = item.strip().lower()
        if not name:
            continue
        if name not in JOB_POOLS:
            raise ValueError(f"Unknown worker pool: {name}")
        if name not in selected:
            selected.append(name)
    return tuple(selected) if selected else None


def build_provider_semaphores(limits: dict[str, int] | None = None) -> dict[str, asyncio.Semaphore]:
    """Create per-provider asyncio concurrency limiters for one worker process."""
    caps = get_settings().provider_concurrency_limits if limits is None else limits
    return {provider: asyncio.Semaphore(max(1, limit)) for provider, limit in caps.items()}


@asynccontextmanager
async def _acquire_provider(
    semaphores: dict[str, asyncio.Semaphore] | None,
    job_type: str,
) -> AsyncIterator[None]:
    provider = provider_for_job_type(job_type)
    sem = semaphores.get(provider) if (semaphores and provider) else None
    if sem is None:
        yield
        return
    async with sem:
        yield


async def _heartbeat_loop(
    sessionmaker: async_sessionmaker[AsyncSession],
    job_id: UUID,
    worker_id: str,
    *,
    lease_seconds: int,
    interval_seconds: float,
) -> None:
    if interval_seconds <= 0:
        return
    while True:
        await asyncio.sleep(interval_seconds)
        try:
            async with sessionmaker.begin() as db:
                still_owned = await jobs_service.renew_heartbeat(db, job_id, worker_id, lease_seconds=lease_seconds)
            if not still_owned:
                log.warning("worker lost job lease", extra={"fields": {"worker": worker_id}})
                return
        except asyncio.CancelledError:
            raise
        except Exception:
            log.warning("worker heartbeat error", extra={"fields": {"worker": worker_id}}, exc_info=True)
            return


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
            replace_previous=bool(payload.get("replace_previous")),
        )
    if job.type == "roadmap.extract":
        return await roadmap_service.extract_roadmap_job(
            db,
            job.user_id,
            dict(payload),
            storage=storage or get_storage_client(),
            router=ai_router or get_model_router(),
        )
    if job.type == resources_importer.JOB_TYPE:
        return await resources_importer.import_file_job(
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


def _job_error_message(job_type: str, exc: BaseException) -> str:
    """Interactive jobs show `error` to the user: keep it to a readable message and never leak internals."""
    if job_type not in INTERACTIVE_JOB_TYPES:
        return f"{type(exc).__name__}: {exc}"
    if isinstance(exc, (AppError, ProviderError)):
        return exc.message
    return "Something went wrong while processing that. Try again."


async def process_one(
    sessionmaker: async_sessionmaker[AsyncSession],
    worker_id: str,
    *,
    job_id: UUID | None = None,
    pools: tuple[str, ...] | None = None,
    lease_seconds: int | None = None,
    heartbeat_seconds: float | None = None,
    provider_semaphores: dict[str, asyncio.Semaphore] | None = None,
    storage: PrivateStorageClient | None = None,
    ai_router: ModelRouter | None = None,
) -> bool:
    """Claim and run at most one due queued job. Returns True if a job was processed."""
    settings = get_settings()
    lease = settings.job_lease_seconds if lease_seconds is None else lease_seconds
    hb_interval = settings.job_heartbeat_interval_seconds if heartbeat_seconds is None else heartbeat_seconds

    async with sessionmaker.begin() as db:
        claim_kwargs: dict[str, object] = {"job_id": job_id}
        if pools is not None:
            claim_kwargs["pools"] = pools
        if lease_seconds is not None:
            claim_kwargs["lease_seconds"] = lease_seconds
        job = await jobs_service.claim_next(db, worker_id, **claim_kwargs)  # type: ignore[arg-type]
        if job is None:
            return False
        claimed_id = job.id
        job_type = job.type
        attempts = getattr(job, "attempts", 1)
        max_attempts = getattr(job, "max_attempts", 3)

    job_token = job_id_var.set(str(claimed_id))
    hb_task = asyncio.create_task(
        _heartbeat_loop(
            sessionmaker,
            claimed_id,
            worker_id,
            lease_seconds=lease,
            interval_seconds=hb_interval,
        )
    )
    try:
        async with _acquire_provider(provider_semaphores, job_type):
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
        permanent = is_permanent_failure(exc) or job_type in INTERACTIVE_JOB_TYPES
        will_dead = permanent or attempts >= max_attempts
        app_metrics.record_job(job_type, succeeded=False, dead=will_dead)
        log.exception("job failed", extra={"fields": {"job_id": str(claimed_id), "worker": worker_id}})
        async with sessionmaker.begin() as db:
            failed = (await db.execute(select(Job).where(Job.id == claimed_id))).scalar_one_or_none()
            if failed is not None:
                err_msg = _job_error_message(job_type, exc)
                if permanent:
                    await jobs_service.mark_failed(db, failed, err_msg, permanent=True)
                else:
                    await jobs_service.mark_failed(db, failed, err_msg)
    finally:
        hb_task.cancel()
        try:
            await hb_task
        except asyncio.CancelledError:
            pass
        job_id_var.reset(job_token)
    return True


async def process_job_in_background(
    job_id: UUID,
    *,
    storage: PrivateStorageClient | None = None,
    ai_router: ModelRouter | None = None,
) -> None:
    """In-process runner triggered after `/onboarding/complete`, `/timetable/import`, or integration syncs."""
    await process_one(get_sessionmaker(), f"api-bg-{os.getpid()}", job_id=job_id, storage=storage, ai_router=ai_router)


async def process_pool_once(
    sessionmaker: async_sessionmaker[AsyncSession],
    worker_id: str,
    *,
    pools: tuple[str, ...] | None = None,
    concurrency: int = 1,
    lease_seconds: int | None = None,
    provider_semaphores: dict[str, asyncio.Semaphore] | None = None,
) -> int:
    """Run up to `concurrency` queued jobs concurrently inside one worker batch."""
    slots = max(1, concurrency)
    if slots == 1:
        did = await process_one(
            sessionmaker,
            worker_id,
            pools=pools,
            lease_seconds=lease_seconds,
            provider_semaphores=provider_semaphores,
        )
        return 1 if did else 0

    results = await asyncio.gather(
        *(
            process_one(
                sessionmaker,
                f"{worker_id}:{idx}",
                pools=pools,
                lease_seconds=lease_seconds,
                provider_semaphores=provider_semaphores,
            )
            for idx in range(slots)
        )
    )
    return sum(1 for r in results if r)


def _resolve_concurrency(pools: tuple[str, ...] | None, explicit: int | None) -> int:
    if explicit is not None:
        return max(1, explicit)
    caps = get_settings().job_pool_concurrency
    if pools:
        return max(1, min(caps.get(p, 2) for p in pools))
    return max(1, caps.get("default", 2))


async def run_worker(
    poll_seconds: float = 2.0,
    max_iterations: int | None = None,
    *,
    pools: tuple[str, ...] | None = None,
    concurrency: int | None = None,
    lease_seconds: int | None = None,
) -> None:
    settings = get_settings()
    configure_logging(settings.log_level)
    init_sentry(settings.sentry_dsn, settings.app_env)
    resolved_pools = parse_pools(os.environ.get("WORKER_POOL")) if pools is None else pools
    slots = _resolve_concurrency(resolved_pools, concurrency)
    provider_semaphores = build_provider_semaphores(settings.provider_concurrency_limits)
    sessionmaker = get_sessionmaker()
    pool_label = ",".join(resolved_pools) if resolved_pools else "all"
    worker_id = f"worker-{pool_label}-{os.getpid()}"
    iterations = 0
    while max_iterations is None or iterations < max_iterations:
        iterations += 1
        if iterations == 1 or iterations % 5 == 0:
            async with sessionmaker.begin() as db:
                requeued, dead = await jobs_service.recover_stale_jobs(db, pools=resolved_pools)
            if requeued or dead:
                log.warning(
                    "recovered stale worker leases",
                    extra={"fields": {"worker": worker_id, "requeued": requeued, "dead": dead}},
                )
        processed = await process_pool_once(
            sessionmaker,
            worker_id,
            pools=resolved_pools,
            concurrency=slots,
            lease_seconds=lease_seconds,
            provider_semaphores=provider_semaphores,
        )
        if iterations % 15 == 0:
            log.info("worker heartbeat", extra={"fields": {"worker": worker_id, "pool": pool_label}})
        if processed == 0:
            await asyncio.sleep(poll_seconds)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Kairon background job worker")
    parser.add_argument("--pool", default=None, help="Comma-separated pools (ai,imports,sync,notifications,default)")
    parser.add_argument("--concurrency", type=int, default=None, help="Max concurrent jobs in this worker process")
    parser.add_argument("--poll-seconds", type=float, default=2.0, help="Idle poll sleep in seconds")
    args = parser.parse_args()
    asyncio.run(
        run_worker(
            poll_seconds=args.poll_seconds,
            pools=parse_pools(args.pool),
            concurrency=args.concurrency,
        )
    )
