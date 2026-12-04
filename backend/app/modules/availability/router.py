from datetime import date
from typing import Any
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.availability import service
from app.modules.availability.models import AvailabilityRule
from app.modules.availability.schemas import FreeWindow, RuleCreate, RuleOut, RuleUpdate
from app.shared.pagination import PageParams, page_params

router = APIRouter(prefix="/availability", tags=["availability"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("")
async def list_rules(
    params: PageParams = Depends(page_params), user: CurrentUser = Reads, db: AsyncSession = Db
) -> dict[str, Any]:
    page = await service.list_rules(db, user.id, params)
    page["items"] = [RuleOut.model_validate(r) for r in page["items"]]
    return page


@router.get("/free", response_model=list[FreeWindow])
async def free_time(
    start: date = Query(), end: date = Query(), user: CurrentUser = Reads, db: AsyncSession = Db
) -> list[FreeWindow]:
    """Free windows for local days start..end (inclusive, ≤ 31 days) in the profile timezone."""
    return await service.free_time(db, user.id, start, end)


@router.post("", status_code=201, response_model=RuleOut)
async def create_rule(body: RuleCreate, user: CurrentUser = Writes, db: AsyncSession = Db) -> AvailabilityRule:
    return await service.create_rule(db, user.id, body)


@router.patch("/{rule_id}", response_model=RuleOut)
async def update_rule(
    rule_id: UUID, body: RuleUpdate, user: CurrentUser = Writes, db: AsyncSession = Db
) -> AvailabilityRule:
    return await service.update_rule(db, user.id, rule_id, body)


@router.delete("/{rule_id}", status_code=204)
async def delete_rule(rule_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> Response:
    await service.delete_rule(db, user.id, rule_id)
    return Response(status_code=204)
