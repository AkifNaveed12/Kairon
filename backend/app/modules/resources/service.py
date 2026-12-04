from typing import Any
from uuid import UUID

from sqlalchemy import delete, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.modules.goals.models import Goal
from app.modules.resources.domain import provider
from app.modules.resources.models import Resource, ResourceLink
from app.modules.resources.schemas import LinksUpdate, ResourceCreate, ResourceOut, ResourceUpdate
from app.modules.roadmaps.models import RoadmapItem
from app.shared.ownership import apply_changes, get_owned
from app.shared.pagination import PageParams

NOT_FOUND = "RESOURCE_NOT_FOUND"


def _invalid(field: str, message: str) -> AppError:
    return AppError(422, "VALIDATION_ERROR", "Request validation failed.", {field: message})


async def _links(db: AsyncSession, resource_ids: list[UUID]) -> dict[UUID, tuple[list[UUID], list[UUID]]]:
    rows = await db.execute(
        select(ResourceLink.resource_id, ResourceLink.goal_id, ResourceLink.roadmap_item_id).where(
            ResourceLink.resource_id.in_(resource_ids)
        )
    )
    links: dict[UUID, tuple[list[UUID], list[UUID]]] = {rid: ([], []) for rid in resource_ids}
    for rid, goal_id, item_id in rows:
        if goal_id is not None:
            links[rid][0].append(goal_id)
        if item_id is not None:
            links[rid][1].append(item_id)
    return links


def _out(r: Resource, links: tuple[list[UUID], list[UUID]]) -> ResourceOut:
    return ResourceOut(
        id=r.id,
        title=r.title,
        url=r.url,
        type=r.type,
        provider=r.provider,
        progress_percent=r.progress_percent,
        metadata=r.metadata_,
        goal_ids=sorted(links[0]),
        roadmap_item_ids=sorted(links[1]),
        created_at=r.created_at,
        updated_at=r.updated_at,
    )


async def _replace_links(
    db: AsyncSession, user_id: UUID, resource_id: UUID, body: LinksUpdate | ResourceCreate
) -> None:
    """Links only to the caller's own goals/steps; anything else is a 422 (never reveal others' ids)."""
    goal_ids, item_ids = set(body.goal_ids), set(body.roadmap_item_ids)
    for model, ids, field in ((Goal, goal_ids, "goal_ids"), (RoadmapItem, item_ids, "roadmap_item_ids")):
        if ids:
            owned = await db.execute(select(func.count()).where(model.id.in_(ids), model.user_id == user_id))
            if owned.scalar_one() != len(ids):
                raise _invalid(field, "Link only to your own goals and steps.")
    await db.execute(delete(ResourceLink).where(ResourceLink.resource_id == resource_id))
    db.add_all(ResourceLink(user_id=user_id, resource_id=resource_id, goal_id=g) for g in goal_ids)
    db.add_all(ResourceLink(user_id=user_id, resource_id=resource_id, roadmap_item_id=i) for i in item_ids)
    await db.flush()


async def list_resources(
    db: AsyncSession,
    user_id: UUID,
    params: PageParams,
    goal_id: UUID | None,
    roadmap_item_id: UUID | None,
    type_: str | None,
) -> dict[str, Any]:
    query = select(Resource).where(Resource.user_id == user_id)
    if type_ is not None:
        query = query.where(Resource.type == type_)
    for column, value in ((ResourceLink.goal_id, goal_id), (ResourceLink.roadmap_item_id, roadmap_item_id)):
        if value is not None:
            query = query.where(Resource.id.in_(select(ResourceLink.resource_id).where(column == value)))
    total = (await db.execute(select(func.count()).select_from(query.subquery()))).scalar_one()
    rows = list(
        (
            await db.execute(
                query.order_by(Resource.created_at.desc(), Resource.id)
                .limit(params.limit)
                .offset((params.page - 1) * params.limit)
            )
        ).scalars()
    )
    links = await _links(db, [r.id for r in rows])
    return {
        "items": [_out(r, links[r.id]) for r in rows],
        "pagination": {
            "page": params.page,
            "limit": params.limit,
            "total": total,
            "has_next": params.page * params.limit < total,
        },
    }


async def _resource(db: AsyncSession, user_id: UUID, resource_id: UUID) -> Resource:
    return await get_owned(db, Resource, resource_id, user_id, NOT_FOUND)


async def get_resource(db: AsyncSession, user_id: UUID, resource_id: UUID) -> ResourceOut:
    r = await _resource(db, user_id, resource_id)
    return _out(r, (await _links(db, [r.id]))[r.id])


async def create_resource(db: AsyncSession, user_id: UUID, body: ResourceCreate) -> ResourceOut:
    title = body.title or (provider(body.url) if body.url else None)
    if not title:
        raise _invalid("title", "Give the resource a title or a link.")
    resource = Resource(
        user_id=user_id,
        title=title,
        url=body.url,
        type=body.type,
        provider=provider(body.url) if body.url else None,
        progress_percent=body.progress_percent,
        metadata_=body.metadata,
    )
    db.add(resource)
    await db.flush()
    await _replace_links(db, user_id, resource.id, body)
    return await get_resource(db, user_id, resource.id)


async def update_resource(db: AsyncSession, user_id: UUID, resource_id: UUID, body: ResourceUpdate) -> ResourceOut:
    resource = await _resource(db, user_id, resource_id)
    changes = body.model_dump(exclude_unset=True)
    for key in ("title", "type", "progress_percent", "metadata"):
        if key in changes and changes[key] is None:
            raise _invalid(key, "Cannot be null.")
    if "metadata" in changes:
        changes["metadata_"] = changes.pop("metadata")
    if "url" in changes:
        changes["provider"] = provider(changes["url"]) if changes["url"] else None
    apply_changes(resource, changes)
    await db.flush()
    return await get_resource(db, user_id, resource_id)


async def set_links(db: AsyncSession, user_id: UUID, resource_id: UUID, body: LinksUpdate) -> ResourceOut:
    await _resource(db, user_id, resource_id)
    await _replace_links(db, user_id, resource_id, body)
    return await get_resource(db, user_id, resource_id)


async def delete_resource(db: AsyncSession, user_id: UUID, resource_id: UUID) -> None:
    await db.delete(await _resource(db, user_id, resource_id))
