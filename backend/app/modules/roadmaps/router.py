from typing import Any
from uuid import UUID

from fastapi import APIRouter, Depends, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.roadmaps import service
from app.modules.roadmaps.schemas import (
    ItemCreate,
    ItemOut,
    ItemUpdate,
    Prerequisites,
    Reorder,
    RoadmapCreate,
    RoadmapOut,
    RoadmapUpdate,
)
from app.shared.pagination import PageParams, page_params

router = APIRouter(prefix="/roadmaps", tags=["roadmaps"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("")
async def list_roadmaps(
    goal_id: UUID | None = None,
    params: PageParams = Depends(page_params),
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> dict[str, Any]:
    return await service.list_roadmaps(db, user.id, params, goal_id)


@router.post("", status_code=201)
async def create_roadmap(body: RoadmapCreate, user: CurrentUser = Writes, db: AsyncSession = Db) -> RoadmapOut:
    return await service.create_roadmap(db, user.id, body)


@router.get("/items")
async def list_all_items(user: CurrentUser = Reads, db: AsyncSession = Db) -> list[ItemOut]:
    """Bulk list caller-owned roadmap items across all roadmaps to avoid N+1 workspace fetches."""
    return await service.list_all_items(db, user.id)


@router.get("/{roadmap_id}")
async def get_roadmap(roadmap_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> RoadmapOut:
    return await service.get_roadmap(db, user.id, roadmap_id)


@router.patch("/{roadmap_id}")
async def update_roadmap(
    roadmap_id: UUID, body: RoadmapUpdate, user: CurrentUser = Writes, db: AsyncSession = Db
) -> RoadmapOut:
    return await service.update_roadmap(db, user.id, roadmap_id, body)


@router.delete("/{roadmap_id}", status_code=204)
async def delete_roadmap(roadmap_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> Response:
    await service.delete_roadmap(db, user.id, roadmap_id)
    return Response(status_code=204)


@router.get("/{roadmap_id}/items")
async def list_items(roadmap_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> list[ItemOut]:
    """Every item (≤ 500), flat, ordered by position; rebuild the tree with `parent_item_id`."""
    return await service.list_items(db, user.id, roadmap_id)


@router.post("/{roadmap_id}/items", status_code=201)
async def create_item(roadmap_id: UUID, body: ItemCreate, user: CurrentUser = Writes, db: AsyncSession = Db) -> ItemOut:
    return await service.create_item(db, user.id, roadmap_id, body)


@router.post("/{roadmap_id}/items/reorder")
async def reorder_items(
    roadmap_id: UUID, body: Reorder, user: CurrentUser = Writes, db: AsyncSession = Db
) -> list[ItemOut]:
    return await service.reorder(db, user.id, roadmap_id, body)


@router.patch("/{roadmap_id}/items/{item_id}")
async def update_item(
    roadmap_id: UUID, item_id: UUID, body: ItemUpdate, user: CurrentUser = Writes, db: AsyncSession = Db
) -> ItemOut:
    return await service.update_item(db, user.id, roadmap_id, item_id, body)


@router.delete("/{roadmap_id}/items/{item_id}", status_code=204)
async def delete_item(roadmap_id: UUID, item_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> Response:
    await service.delete_item(db, user.id, roadmap_id, item_id)
    return Response(status_code=204)


@router.put("/{roadmap_id}/items/{item_id}/prerequisites")
async def set_prerequisites(
    roadmap_id: UUID, item_id: UUID, body: Prerequisites, user: CurrentUser = Writes, db: AsyncSession = Db
) -> ItemOut:
    return await service.set_prerequisites(db, user.id, roadmap_id, item_id, body)
