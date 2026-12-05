from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.notifications import service
from app.modules.notifications.schemas import NotificationFeedOut, PreferencesIn, PreferencesOut

router = APIRouter(prefix="/notifications", tags=["notifications"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("", response_model=NotificationFeedOut)
async def list_notifications(
    limit: int = Query(50, ge=1, le=100), user: CurrentUser = Reads, db: AsyncSession = Db
) -> NotificationFeedOut:
    """Visible (past quiet hours), not dismissed, not expired; newest first."""
    return await service.feed(db, user.id, limit=limit)


@router.post("/read-all")
async def read_all(user: CurrentUser = Writes, db: AsyncSession = Db) -> dict[str, int]:
    return {"updated": await service.mark_all_read(db, user.id)}


@router.get("/preferences", response_model=PreferencesOut)
async def get_preferences(user: CurrentUser = Reads, db: AsyncSession = Db) -> PreferencesOut:
    return await service.get_preferences(db, user.id)


@router.put("/preferences", response_model=PreferencesOut)
async def put_preferences(body: PreferencesIn, user: CurrentUser = Writes, db: AsyncSession = Db) -> PreferencesOut:
    return await service.set_preferences(db, user.id, body)


@router.post("/{notification_id}/read", status_code=204)
async def read(notification_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> Response:
    await service.mark_read(db, user.id, notification_id)
    return Response(status_code=204)


@router.post("/{notification_id}/dismiss", status_code=204)
async def dismiss(notification_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> Response:
    await service.dismiss(db, user.id, notification_id)
    return Response(status_code=204)
