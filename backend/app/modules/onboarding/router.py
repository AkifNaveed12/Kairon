from fastapi import APIRouter, BackgroundTasks, Body, Depends, Header

from app.core.auth import CurrentUser
from app.core.database import get_sessionmaker
from app.core.rate_limit import limited
from app.modules.onboarding import service
from app.modules.onboarding.schemas import OnboardingCompleteIn, OnboardingCompleteOut
from app.workers.runner import process_job_in_background

router = APIRouter(prefix="/onboarding", tags=["onboarding"])
Writes = Depends(limited("writes"))


@router.post("/complete", response_model=OnboardingCompleteOut)
async def complete_onboarding(
    background_tasks: BackgroundTasks,
    body: OnboardingCompleteIn = Body(default_factory=OnboardingCompleteIn),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
) -> OnboardingCompleteOut:
    # Commit before returning so BackgroundTasks never reads or locks uncommitted profile/job rows.
    async with get_sessionmaker().begin() as db:
        out, should_run = await service.complete_onboarding(db, user.id, body, idempotency_key=idempotency_key)
    if should_run:
        background_tasks.add_task(process_job_in_background, out.job_id)
    return out
