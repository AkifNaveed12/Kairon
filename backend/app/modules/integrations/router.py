import html

from fastapi import APIRouter, Body, Depends, Query, Request, Response
from fastapi.responses import HTMLResponse
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session, get_sessionmaker
from app.core.errors import AppError
from app.core.rate_limit import limited
from app.modules.integrations import service
from app.modules.integrations.providers.google_calendar.adapter import GoogleCalendarPort, get_google_calendar_adapter
from app.modules.integrations.schemas import (
    DisconnectOut,
    GoogleSyncIn,
    GoogleSyncOut,
    IntegrationsListOut,
    OAuthConnectOut,
)

router = APIRouter(prefix="/integrations", tags=["integrations"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)
GoogleDep = Depends(get_google_calendar_adapter)


@router.get("", response_model=IntegrationsListOut)
async def list_integrations(user: CurrentUser = Reads, db: AsyncSession = Db) -> IntegrationsListOut:
    return await service.list_integrations(db, user.id)


@router.post("/google-calendar/connect", response_model=OAuthConnectOut)
async def connect_google_calendar(
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
    adapter: GoogleCalendarPort = GoogleDep,
) -> OAuthConnectOut:
    return await service.start_google_connect(db, user.id, adapter=adapter)


@router.get("/google-calendar/callback", response_model=None)
async def google_calendar_callback(
    request: Request,
    code: str = Query(min_length=1, max_length=1024),
    state: str = Query(min_length=1, max_length=2048),
    adapter: GoogleCalendarPort = GoogleDep,
) -> Response | dict[str, object]:
    """Completes Google OAuth callback via signed single-use state (no client bearer needed in browser redirect)."""
    async with get_sessionmaker().begin() as db:
        out = await service.complete_google_callback(db, code=code, state=state, adapter=adapter)
    if "text/html" in (request.headers.get("accept") or "").lower():
        safe_status = html.escape(out.status)
        return HTMLResponse(
            f"<!doctype html><html><body><h2>Google Calendar {safe_status}</h2>"
            "<p>You can close this window and return to Kairon.</p></body></html>"
        )
    return out.model_dump(mode="json")


@router.post("/google-calendar/sync", response_model=GoogleSyncOut)
async def sync_google_calendar(
    body: GoogleSyncIn = Body(default_factory=GoogleSyncIn),
    user: CurrentUser = Writes,
    adapter: GoogleCalendarPort = GoogleDep,
) -> GoogleSyncOut:
    # Commit connection error/reauthorization state even when Google Calendar is temporarily unavailable.
    async with get_sessionmaker().begin() as db:
        out = await service.sync_google_calendar(db, user.id, body, adapter=adapter)
    if out.status == "reauthorization_required":
        raise AppError(409, "REAUTHORIZATION_REQUIRED", "Google Calendar needs reconnection.")
    return out


@router.post("/google-calendar/disconnect", response_model=DisconnectOut)
async def disconnect_google_calendar(
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
    adapter: GoogleCalendarPort = GoogleDep,
) -> DisconnectOut:
    return await service.disconnect_google_calendar(db, user.id, adapter=adapter)
