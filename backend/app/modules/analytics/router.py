from datetime import date

from fastapi import APIRouter, Depends, Query
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.analytics import service
from app.modules.analytics.schemas import AnalyticsOverviewOut, AnalyticsRefreshOut, DashboardOut

router = APIRouter(tags=["analytics"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("/dashboard", response_model=DashboardOut)
async def get_dashboard(
    date_param: date | None = Query(None, alias="date"),
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> DashboardOut:
    return await service.get_dashboard(db, user.id, target_date=date_param)


@router.get("/analytics/overview", response_model=AnalyticsOverviewOut)
async def get_analytics_overview(
    days: int = Query(7, ge=1, le=90),
    end_date: date | None = None,
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> AnalyticsOverviewOut:
    return await service.get_overview(db, user.id, days=days, target_date=end_date)


@router.post("/analytics/refresh", response_model=AnalyticsRefreshOut)
async def refresh_analytics(
    async_job: bool = Query(False, alias="async"),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> AnalyticsRefreshOut:
    if async_job:
        return await service.enqueue_refresh(db, user.id)
    updated = await service.aggregate_snapshots(db, user.id)
    return AnalyticsRefreshOut(status="succeeded", days_updated=updated)
