from uuid import UUID

from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.jobs import service
from app.modules.jobs.models import Job
from app.modules.jobs.schemas import JobOut

router = APIRouter(prefix="/jobs", tags=["jobs"])
Reads = Depends(limited("reads"))
Db = Depends(get_session)


@router.get("/{job_id}", response_model=JobOut)
async def get_job(job_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> Job:
    return await service.get_job(db, user.id, job_id)
