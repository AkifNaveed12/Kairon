from datetime import datetime
from typing import Any
from uuid import UUID

from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.progress import service
from app.modules.progress.schemas import ProgressSummaryOut
from app.shared.pagination import PageParams, page_params

router = APIRouter(tags=["progress"])
Reads = Depends(limited("reads"))
Db = Depends(get_session)


@router.get("/progress/summary")
async def progress_summary(
    start: datetime | None = None,
    end: datetime | None = None,
    goal_id: UUID | None = None,
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> ProgressSummaryOut:
    return await service.get_progress_summary(db, user.id, start=start, end=end, goal_id=goal_id)


@router.get("/activity")
async def list_activity(
    start: datetime | None = None,
    end: datetime | None = None,
    task_id: UUID | None = None,
    activity_type: str | None = None,
    params: PageParams = Depends(page_params),
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> dict[str, Any]:
    return await service.list_activity(
        db, user.id, params, start=start, end=end, task_id=task_id, activity_type=activity_type
    )
