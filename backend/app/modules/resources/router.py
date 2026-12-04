from typing import Any
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.resources import service
from app.modules.resources.schemas import LinksUpdate, ResourceCreate, ResourceOut, ResourceType, ResourceUpdate
from app.shared.pagination import PageParams, page_params

router = APIRouter(prefix="/resources", tags=["resources"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("")
async def list_resources(
    goal_id: UUID | None = None,
    roadmap_item_id: UUID | None = None,
    type: ResourceType | None = Query(None),  # noqa: A002 — public query name
    params: PageParams = Depends(page_params),
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> dict[str, Any]:
    return await service.list_resources(db, user.id, params, goal_id, roadmap_item_id, type)


@router.post("", status_code=201)
async def create_resource(body: ResourceCreate, user: CurrentUser = Writes, db: AsyncSession = Db) -> ResourceOut:
    return await service.create_resource(db, user.id, body)


@router.get("/{resource_id}")
async def get_resource(resource_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> ResourceOut:
    return await service.get_resource(db, user.id, resource_id)


@router.patch("/{resource_id}")
async def update_resource(
    resource_id: UUID, body: ResourceUpdate, user: CurrentUser = Writes, db: AsyncSession = Db
) -> ResourceOut:
    return await service.update_resource(db, user.id, resource_id, body)


@router.put("/{resource_id}/links")
async def set_links(
    resource_id: UUID, body: LinksUpdate, user: CurrentUser = Writes, db: AsyncSession = Db
) -> ResourceOut:
    """Replaces every goal/step link of the resource."""
    return await service.set_links(db, user.id, resource_id, body)


@router.delete("/{resource_id}", status_code=204)
async def delete_resource(resource_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> Response:
    await service.delete_resource(db, user.id, resource_id)
    return Response(status_code=204)
