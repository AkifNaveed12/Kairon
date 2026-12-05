"""Phase 17 — n8n triggers (planning.md §32). n8n decides *when*; these enqueue the same jobs the app uses."""

from typing import Literal
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.modules.integrations.github_service import JOB_TYPE as GITHUB_SYNC
from app.modules.integrations.models import Integration
from app.modules.jobs.domain import pool_for_job_type
from app.modules.jobs.models import Job
from app.modules.profile.models import Profile

Trigger = Literal["github-sync", "calendar-sync", "weekly-review"]

# trigger → (job type, payload)
_JOBS: dict[str, tuple[str, dict[str, str]]] = {
    "github-sync": (GITHUB_SYNC, {}),
    "calendar-sync": ("calendar.sync", {}),
    "weekly-review": ("schedule.reschedule", {"reason": "system"}),
}
_PROVIDER = {"github-sync": "github", "calendar-sync": "google_calendar"}
_SYNCABLE = ("connected", "error")  # reauthorization_required waits for the user; error retries


async def _targets(db: AsyncSession, trigger: Trigger) -> list[UUID]:
    if trigger == "weekly-review":
        q = select(Profile.id).where(Profile.onboarding_completed.is_(True))
    else:
        q = select(Integration.user_id).where(
            Integration.provider == _PROVIDER[trigger], Integration.status.in_(_SYNCABLE)
        )
    return list((await db.execute(q)).scalars())


async def run_trigger(db: AsyncSession, trigger: Trigger, run_key: str) -> tuple[int, int]:
    """Enqueues one job per eligible user. Returns (enqueued, skipped).

    The job idempotency key is `n8n:<trigger>:<run_key>`, so a retried or duplicated n8n execution for the
    same run slot inserts nothing new. Users who already have the same job queued or running are skipped too.
    """
    job_type, payload = _JOBS[trigger]
    users = await _targets(db, trigger)
    if not users:
        return 0, 0
    busy = set(
        (
            await db.execute(
                select(Job.user_id).where(
                    Job.user_id.in_(users), Job.type == job_type, Job.status.in_(("queued", "running"))
                )
            )
        ).scalars()
    )
    fresh = [u for u in users if u not in busy]
    enqueued = 0
    if fresh:
        result = await db.execute(
            insert(Job)
            .values(
                [
                    {
                        "user_id": u,
                        "type": job_type,
                        "pool": pool_for_job_type(job_type),
                        "status": "queued",
                        "payload": payload,
                        "idempotency_key": f"n8n:{trigger}:{run_key}",
                    }
                    for u in fresh
                ]
            )
            .on_conflict_do_nothing(index_elements=["user_id", "idempotency_key"])
            .returning(Job.id)
        )
        enqueued = len(result.all())
    return enqueued, len(users) - enqueued
