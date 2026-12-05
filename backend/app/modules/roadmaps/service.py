from datetime import UTC, datetime
from typing import Any
from uuid import UUID

from sqlalchemy import Select, delete, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.modules.goals import service as goals_service
from app.modules.roadmaps import domain
from app.modules.roadmaps.models import Roadmap, RoadmapItem, RoadmapItemPrerequisite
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
from app.shared.ownership import apply_changes, get_owned
from app.shared.pagination import PageParams

ROADMAP_NOT_FOUND = "ROADMAP_NOT_FOUND"
ITEM_NOT_FOUND = "ROADMAP_ITEM_NOT_FOUND"


def _invalid(field: str, message: str) -> AppError:
    return AppError(422, "VALIDATION_ERROR", "Request validation failed.", {field: message})


# --- roadmaps -------------------------------------------------------------------------------------------------------


def _with_counts(query: Select[Any]) -> Select[Any]:
    items = (
        select(
            RoadmapItem.roadmap_id,
            func.count().label("total"),
            func.count().filter(RoadmapItem.status == "completed").label("completed"),
            func.count().filter(RoadmapItem.status == "skipped").label("skipped"),
        )
        .group_by(RoadmapItem.roadmap_id)
        .subquery()
    )
    return query.add_columns(items.c.total, items.c.completed, items.c.skipped).outerjoin(
        items, items.c.roadmap_id == Roadmap.id
    )


def _out(roadmap: Roadmap, total: int | None, completed: int | None, skipped: int | None) -> RoadmapOut:
    counted = (total or 0) - (skipped or 0)
    done = completed or 0
    return RoadmapOut(
        id=roadmap.id,
        goal_id=roadmap.goal_id,
        title=roadmap.title,
        description=roadmap.description,
        status=roadmap.status,
        target_date=roadmap.target_date,
        items_count=total or 0,
        completed_count=done,
        progress_percent=round(100 * done / counted) if counted else 0,
        created_at=roadmap.created_at,
        updated_at=roadmap.updated_at,
    )


async def list_roadmaps(db: AsyncSession, user_id: UUID, params: PageParams, goal_id: UUID | None) -> dict[str, Any]:
    base = select(Roadmap).where(Roadmap.user_id == user_id)
    if goal_id is not None:
        base = base.where(Roadmap.goal_id == goal_id)
    total = (await db.execute(select(func.count()).select_from(base.subquery()))).scalar_one()
    rows = await db.execute(
        _with_counts(base)
        .order_by(Roadmap.created_at, Roadmap.id)
        .limit(params.limit)
        .offset((params.page - 1) * params.limit)
    )
    return {
        "items": [_out(*row) for row in rows],
        "pagination": {
            "page": params.page,
            "limit": params.limit,
            "total": total,
            "has_next": params.page * params.limit < total,
        },
    }


async def _roadmap(db: AsyncSession, user_id: UUID, roadmap_id: UUID) -> Roadmap:
    return await get_owned(db, Roadmap, roadmap_id, user_id, ROADMAP_NOT_FOUND)


async def get_roadmap(db: AsyncSession, user_id: UUID, roadmap_id: UUID) -> RoadmapOut:
    await _roadmap(db, user_id, roadmap_id)
    row = (await db.execute(_with_counts(select(Roadmap).where(Roadmap.id == roadmap_id)))).one()
    return _out(*row)


async def create_roadmap(db: AsyncSession, user_id: UUID, body: RoadmapCreate) -> RoadmapOut:
    await goals_service.get_goal(db, user_id, body.goal_id)  # the goal must be the caller's
    roadmap = Roadmap(user_id=user_id, **body.model_dump())
    db.add(roadmap)
    await db.flush()
    return _out(roadmap, 0, 0, 0)


async def update_roadmap(db: AsyncSession, user_id: UUID, roadmap_id: UUID, body: RoadmapUpdate) -> RoadmapOut:
    roadmap = await _roadmap(db, user_id, roadmap_id)
    changes = body.model_dump(exclude_unset=True)
    for key in ("title", "status"):
        if key in changes and changes[key] is None:
            raise _invalid(key, "Cannot be null.")
    apply_changes(roadmap, changes)
    await db.flush()
    return await get_roadmap(db, user_id, roadmap_id)


async def delete_roadmap(db: AsyncSession, user_id: UUID, roadmap_id: UUID) -> None:
    await db.delete(await _roadmap(db, user_id, roadmap_id))


# --- items ----------------------------------------------------------------------------------------------------------


async def _items(db: AsyncSession, roadmap_id: UUID) -> list[RoadmapItem]:
    query = select(RoadmapItem).where(RoadmapItem.roadmap_id == roadmap_id).order_by(RoadmapItem.position)
    return list((await db.execute(query)).scalars())


async def _edges(db: AsyncSession, item_ids: list[UUID]) -> dict[UUID, set[UUID]]:
    rows = await db.execute(
        select(RoadmapItemPrerequisite.item_id, RoadmapItemPrerequisite.prerequisite_id).where(
            RoadmapItemPrerequisite.item_id.in_(item_ids)
        )
    )
    edges: dict[UUID, set[UUID]] = {}
    for item_id, prereq in rows:
        edges.setdefault(item_id, set()).add(prereq)
    return edges


def _place(items: list[RoadmapItem], item: RoadmapItem, parent: UUID | None, position: int | None) -> None:
    """Puts `item` among `parent`'s children at `position` (default: last) and renumbers both groups gap-free."""
    old_parent = item.parent_item_id
    item.parent_item_id = parent
    siblings = [i for i in items if i.parent_item_id == parent and i is not item]
    siblings.insert(len(siblings) if position is None else min(position, len(siblings)), item)
    for index, sibling in enumerate(siblings):
        sibling.position = index
    if old_parent != parent:
        for index, sibling in enumerate(i for i in items if i.parent_item_id == old_parent and i is not item):
            sibling.position = index


def _check_parent(items: list[RoadmapItem], item_id: UUID | None, parent: UUID | None) -> None:
    by_id = {i.id: i for i in items}
    if parent is None:
        return
    if parent not in by_id:
        raise _invalid("parent_item_id", "Parent must be an item of this roadmap.")
    parents = {i.id: i.parent_item_id for i in items}
    if item_id is not None and domain.parent_creates_cycle(parents, item_id, parent):
        raise _invalid("parent_item_id", "An item can't be nested inside itself.")
    height = domain.subtree_height(parents, item_id) if item_id is not None else 1
    if domain.depth(parents, parent) + height > domain.MAX_DEPTH:
        raise _invalid("parent_item_id", f"Steps can be nested at most {domain.MAX_DEPTH} levels deep.")


async def _item_out(db: AsyncSession, item: RoadmapItem) -> ItemOut:
    out = ItemOut.model_validate(item)
    out.prerequisite_ids = sorted((await _edges(db, [item.id])).get(item.id, set()))
    return out


async def list_items(db: AsyncSession, user_id: UUID, roadmap_id: UUID) -> list[ItemOut]:
    await _roadmap(db, user_id, roadmap_id)
    items = await _items(db, roadmap_id)
    edges = await _edges(db, [i.id for i in items])
    result = []
    for item in items:
        out = ItemOut.model_validate(item)
        out.prerequisite_ids = sorted(edges.get(item.id, set()))
        result.append(out)
    return result


async def list_all_items(db: AsyncSession, user_id: UUID, *, limit: int = 1000) -> list[ItemOut]:
    """Fetch all caller-owned roadmap items in one query so workspace goals load without N+1 requests."""
    items = list(
        (
            await db.execute(
                select(RoadmapItem)
                .where(RoadmapItem.user_id == user_id)
                .order_by(RoadmapItem.roadmap_id, RoadmapItem.position, RoadmapItem.id)
                .limit(limit)
            )
        ).scalars()
    )
    edges = await _edges(db, [i.id for i in items])
    result = []
    for item in items:
        out = ItemOut.model_validate(item)
        out.prerequisite_ids = sorted(edges.get(item.id, set()))
        result.append(out)
    return result


async def _item(db: AsyncSession, user_id: UUID, roadmap_id: UUID, item_id: UUID) -> RoadmapItem:
    await _roadmap(db, user_id, roadmap_id)
    item = await get_owned(db, RoadmapItem, item_id, user_id, ITEM_NOT_FOUND)
    if item.roadmap_id != roadmap_id:
        raise AppError(404, ITEM_NOT_FOUND, "Resource was not found.")
    return item


async def create_item(db: AsyncSession, user_id: UUID, roadmap_id: UUID, body: ItemCreate) -> ItemOut:
    await _roadmap(db, user_id, roadmap_id)
    items = await _items(db, roadmap_id)
    if len(items) >= domain.MAX_ITEMS:
        raise AppError(422, "ROADMAP_TOO_LARGE", f"A roadmap can have at most {domain.MAX_ITEMS} items.")
    _check_parent(items, None, body.parent_item_id)
    values = body.model_dump(exclude={"position", "parent_item_id"})
    item = RoadmapItem(user_id=user_id, roadmap_id=roadmap_id, parent_item_id=None, position=0, **values)
    _place([*items, item], item, body.parent_item_id, body.position)
    db.add(item)
    await db.flush()
    return await _item_out(db, item)


async def update_item(db: AsyncSession, user_id: UUID, roadmap_id: UUID, item_id: UUID, body: ItemUpdate) -> ItemOut:
    item = await _item(db, user_id, roadmap_id, item_id)
    changes = body.model_dump(exclude_unset=True)
    version = changes.pop("version", None)
    if version is not None and version != item.version:
        raise AppError(409, "VERSION_CONFLICT", "This step changed elsewhere. Refresh and try again.")
    for key in ("title", "status"):
        if key in changes and changes[key] is None:
            raise _invalid(key, "Cannot be null.")
    moved = "parent_item_id" in changes or "position" in changes
    parent = changes.pop("parent_item_id", item.parent_item_id)
    position = changes.pop("position", None)
    if moved:
        items = await _items(db, roadmap_id)
        _check_parent(items, item.id, parent)
        _place(items, next(i for i in items if i.id == item.id), parent, position)
    if "status" in changes and changes["status"] != item.status:
        changes["completed_at"] = datetime.now(UTC) if changes["status"] == "completed" else None
    apply_changes(item, changes)
    item.version += 1
    await db.flush()
    return await _item_out(db, item)


async def delete_item(db: AsyncSession, user_id: UUID, roadmap_id: UUID, item_id: UUID) -> None:
    """Deletes the item and its sub-items (cascade), then closes the gap among its siblings."""
    item = await _item(db, user_id, roadmap_id, item_id)
    parent = item.parent_item_id
    await db.delete(item)
    await db.flush()
    siblings = [i for i in await _items(db, roadmap_id) if i.parent_item_id == parent]
    for index, sibling in enumerate(siblings):
        sibling.position = index
    await db.flush()


async def reorder(db: AsyncSession, user_id: UUID, roadmap_id: UUID, body: Reorder) -> list[ItemOut]:
    await _roadmap(db, user_id, roadmap_id)
    items = await _items(db, roadmap_id)
    siblings = {i.id: i for i in items if i.parent_item_id == body.parent_item_id}
    if len(body.item_ids) != len(siblings) or set(body.item_ids) != siblings.keys():
        raise _invalid("item_ids", "List every item of this level exactly once.")
    for index, item_id in enumerate(body.item_ids):
        siblings[item_id].position = index
    await db.flush()
    return await list_items(db, user_id, roadmap_id)


async def set_prerequisites(
    db: AsyncSession, user_id: UUID, roadmap_id: UUID, item_id: UUID, body: Prerequisites
) -> ItemOut:
    item = await _item(db, user_id, roadmap_id, item_id)
    wanted = set(body.prerequisite_ids)
    ids = {i.id for i in await _items(db, roadmap_id)}
    if not wanted <= ids:
        raise _invalid("prerequisite_ids", "Prerequisites must be items of this roadmap.")
    edges = await _edges(db, list(ids))
    if item.id in wanted or domain.prerequisites_create_cycle(edges, item.id, wanted):
        raise AppError(409, "DEPENDENCY_CYCLE", "That would make this step depend on itself.", {"prerequisite_ids": ""})
    await db.execute(delete(RoadmapItemPrerequisite).where(RoadmapItemPrerequisite.item_id == item.id))
    db.add_all(RoadmapItemPrerequisite(item_id=item.id, prerequisite_id=p, user_id=user_id) for p in wanted)
    await db.flush()
    return await _item_out(db, item)
