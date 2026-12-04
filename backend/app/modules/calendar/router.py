from typing import Any, Literal
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response
from pydantic import AwareDatetime
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.calendar import service
from app.modules.calendar.domain import Occurrence
from app.modules.calendar.models import CalendarEvent
from app.modules.calendar.schemas import CalendarEventCreate, CalendarEventOut, CalendarEventUpdate, OccurrenceOut
from app.shared.pagination import PageParams, page_params

router = APIRouter(prefix="/calendar", tags=["calendar"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("/events")
async def list_events(
    source: Literal["manual", "import", "google"] | None = None,
    fixed: bool | None = None,
    params: PageParams = Depends(page_params),
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> dict[str, Any]:
    page = await service.list_events(db, user.id, params, source, fixed)
    page["items"] = [CalendarEventOut.model_validate(e) for e in page["items"]]
    return page


@router.get("/occurrences", response_model=list[OccurrenceOut])
async def list_occurrences(
    start: AwareDatetime = Query(), end: AwareDatetime = Query(), user: CurrentUser = Reads, db: AsyncSession = Db
) -> list[Occurrence]:
    """Recurring events expanded for [start, end) — at most 62 days."""
    return await service.occurrences(db, user.id, start, end)


@router.post("/events", status_code=201, response_model=CalendarEventOut)
async def create_event(body: CalendarEventCreate, user: CurrentUser = Writes, db: AsyncSession = Db) -> CalendarEvent:
    return await service.create_event(db, user.id, body)


@router.get("/events/{event_id}", response_model=CalendarEventOut)
async def get_event(event_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> CalendarEvent:
    return await service.get_event(db, user.id, event_id)


@router.patch("/events/{event_id}", response_model=CalendarEventOut)
async def update_event(
    event_id: UUID, body: CalendarEventUpdate, user: CurrentUser = Writes, db: AsyncSession = Db
) -> CalendarEvent:
    return await service.update_event(db, user.id, event_id, body)


@router.delete("/events/{event_id}", status_code=204)
async def delete_event(event_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> Response:
    await service.delete_event(db, user.id, event_id)
    return Response(status_code=204)
