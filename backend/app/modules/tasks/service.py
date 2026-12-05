from datetime import UTC, datetime
from typing import Any
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.modules.goals import service as goals_service
from app.modules.progress import service as progress_service
from app.modules.progress.domain import apply_work_to_effort
from app.modules.progress.models import ProgressRecord
from app.modules.progress.schemas import ProgressRecordOut
from app.modules.roadmaps.domain import prerequisites_create_cycle
from app.modules.roadmaps.models import Roadmap, RoadmapItem
from app.modules.tasks import domain
from app.modules.tasks.models import Task, TaskChecklistItem, TaskDependency
from app.modules.tasks.schemas import (
    ChecklistItemCreate,
    ChecklistItemUpdate,
    DependencyCreate,
    TaskActionOut,
    TaskComplete,
    TaskCompleteOut,
    TaskCreate,
    TaskOut,
    TaskUpdate,
)
from app.modules.weekly_targets.models import WeeklyTarget
from app.shared.ownership import apply_changes, get_owned
from app.shared.pagination import PageParams, paginate

TASK_NOT_FOUND = "TASK_NOT_FOUND"
DEPENDENCY_NOT_FOUND = "DEPENDENCY_NOT_FOUND"
CHECKLIST_NOT_FOUND = "CHECKLIST_ITEM_NOT_FOUND"
MAX_CHECKLIST_ITEMS = 200


def _invalid(field: str, message: str) -> AppError:
    return AppError(422, "VALIDATION_ERROR", "Request validation failed.", {field: message})


async def _validate_links(
    db: AsyncSession,
    user_id: UUID,
    *,
    goal_id: UUID | None,
    roadmap_item_id: UUID | None,
    weekly_target_id: UUID | None,
) -> UUID | None:
    resolved_goal = goal_id
    if goal_id is not None:
        await goals_service.get_goal(db, user_id, goal_id)
    if roadmap_item_id is not None:
        step = await get_owned(db, RoadmapItem, roadmap_item_id, user_id, "ROADMAP_ITEM_NOT_FOUND")
        roadmap = await get_owned(db, Roadmap, step.roadmap_id, user_id, "ROADMAP_NOT_FOUND")
        if resolved_goal is not None and roadmap.goal_id != resolved_goal:
            raise _invalid("roadmap_item_id", "Roadmap item belongs to a different goal.")
        resolved_goal = roadmap.goal_id
    if weekly_target_id is not None:
        target = await get_owned(db, WeeklyTarget, weekly_target_id, user_id, "WEEKLY_TARGET_NOT_FOUND")
        if resolved_goal is not None and target.goal_id != resolved_goal:
            raise _invalid("weekly_target_id", "Weekly target belongs to a different goal.")
        resolved_goal = target.goal_id
    return resolved_goal


async def list_tasks(
    db: AsyncSession,
    user_id: UUID,
    params: PageParams,
    *,
    goal_id: UUID | None = None,
    roadmap_item_id: UUID | None = None,
    status: list[str] | None = None,
    updated_since: datetime | None = None,
) -> dict[str, Any]:
    query = select(Task).where(Task.user_id == user_id)
    if goal_id is not None:
        query = query.where(Task.goal_id == goal_id)
    if roadmap_item_id is not None:
        query = query.where(Task.roadmap_item_id == roadmap_item_id)
    if updated_since is not None:
        query = query.where(Task.updated_at >= updated_since)
    if status:
        query = query.where(Task.status.in_(status))
    elif updated_since is None:
        query = query.where(Task.status != "archived")
    result = await paginate(db, query.order_by(Task.created_at.desc(), Task.id), params)
    result["items"] = [TaskOut.model_validate(t) for t in result["items"]]
    result["synced_at"] = datetime.now(UTC).isoformat()
    return result


async def get_task(db: AsyncSession, user_id: UUID, task_id: UUID) -> Task:
    return await get_owned(db, Task, task_id, user_id, TASK_NOT_FOUND)


async def create_task(db: AsyncSession, user_id: UUID, body: TaskCreate, *, replan: bool = True) -> Task:
    goal_id = await _validate_links(
        db,
        user_id,
        goal_id=body.goal_id,
        roadmap_item_id=body.roadmap_item_id,
        weekly_target_id=body.weekly_target_id,
    )
    data = body.model_dump()
    data["goal_id"] = goal_id
    data["remaining_minutes"] = body.original_estimate_minutes
    task = Task(user_id=user_id, **data)
    db.add(task)
    await db.flush()
    await progress_service.record_activity(
        db,
        user_id,
        "task_created",
        task_id=task.id,
        goal_id=task.goal_id,
        metadata={"original_estimate_minutes": task.original_estimate_minutes},
    )
    if replan and task.status in {"todo", "in_progress"} and task.remaining_minutes > 0:  # bulk imports replan once
        from app.modules.rescheduling import service as rescheduling_service

        await rescheduling_service.trigger_for_mutation(
            db,
            user_id,
            reason="task_created",
            trigger_label=f"added task '{task.title}'",
        )
    return task


async def update_task(
    db: AsyncSession, user_id: UUID, task_id: UUID, body: TaskUpdate, *, expected_version: int | None = None
) -> Task:
    task = await get_task(db, user_id, task_id)
    changes = body.model_dump(exclude_unset=True)
    body_version = changes.pop("version", None)
    effective_version = expected_version if expected_version is not None else body_version
    if effective_version is not None and effective_version != task.version:
        raise AppError(
            409,
            "VERSION_CONFLICT",
            "This task changed elsewhere. Refresh and try again.",
            {"server_version": str(task.version)},
        )
    for key in ("title", "priority", "status", "remaining_minutes", "is_locked"):
        if key in changes and changes[key] is None:
            raise _invalid(key, "Cannot be null.")

    if any(k in changes for k in ("goal_id", "roadmap_item_id", "weekly_target_id")):
        resolved_goal = await _validate_links(
            db,
            user_id,
            goal_id=changes.get("goal_id", task.goal_id),
            roadmap_item_id=changes.get("roadmap_item_id", task.roadmap_item_id),
            weekly_target_id=changes.get("weekly_target_id", task.weekly_target_id),
        )
        changes["goal_id"] = resolved_goal

    old_remaining = task.remaining_minutes
    old_deadline = task.deadline
    old_priority = task.priority
    old_status = task.status
    if "status" in changes:
        new_status = changes["status"]
        if not domain.can_transition(task.status, new_status):
            raise AppError(
                409,
                "INVALID_STATUS_TRANSITION",
                f"A {task.status} task can't become {new_status}.",
                {"status": new_status},
            )
        if new_status != task.status:
            changes["completed_at"] = datetime.now(UTC) if new_status == "completed" else None
            if new_status == "completed" and "remaining_minutes" not in changes:
                changes["remaining_minutes"] = 0

    apply_changes(task, changes)
    task.version += 1
    await db.flush()

    if "remaining_minutes" in changes and task.remaining_minutes != old_remaining:
        await progress_service.record_activity(
            db,
            user_id,
            "task_estimate_changed",
            task_id=task.id,
            goal_id=task.goal_id,
            metadata={"from": old_remaining, "to": task.remaining_minutes},
        )
    if "status" in changes and changes["status"] in {"skipped", "archived", "paused"}:
        await progress_service.record_activity(
            db,
            user_id,
            f"task_{changes['status']}",
            task_id=task.id,
            goal_id=task.goal_id,
        )
    if (
        task.deadline != old_deadline
        or task.remaining_minutes != old_remaining
        or task.priority != old_priority
        or task.status != old_status
    ):
        from app.modules.rescheduling import service as rescheduling_service

        reason = "deadline_changed" if task.deadline != old_deadline else "progress_changed"
        await rescheduling_service.trigger_for_mutation(
            db,
            user_id,
            reason=reason,
            trigger_label=f"updated '{task.title}'",
        )
    return task


async def complete_task(
    db: AsyncSession, user_id: UUID, task_id: UUID, body: TaskComplete, *, expected_version: int | None = None
) -> TaskCompleteOut:
    task = await get_task(db, user_id, task_id)
    # Doc 18 §24: server-cancelled/archived tasks reject offline completion;
    # already-completed tasks merge safely without double-counting effort.
    if task.status == "completed":
        existing_prog = (
            (
                await db.execute(
                    select(ProgressRecord)
                    .where(ProgressRecord.user_id == user_id, ProgressRecord.task_id == task.id)
                    .order_by(ProgressRecord.recorded_at.desc(), ProgressRecord.created_at.desc())
                    .limit(1)
                )
            )
            .scalars()
            .first()
        )
        progress_out = (
            ProgressRecordOut.model_validate(existing_prog)
            if existing_prog is not None
            else ProgressRecordOut(
                id=task.id,
                task_id=task.id,
                goal_id=task.goal_id,
                schedule_block_id=None,
                focus_session_id=None,
                planned_minutes=task.original_estimate_minutes,
                actual_minutes=task.actual_minutes,
                remaining_minutes=0,
                status="completed",
                recorded_at=task.completed_at or task.updated_at,
                created_at=task.updated_at,
            )
        )
        return TaskCompleteOut(task=TaskOut.model_validate(task), progress=progress_out, schedule_updated=False)
    if not domain.can_transition(task.status, "completed"):
        raise AppError(
            409,
            "INVALID_STATUS_TRANSITION",
            f"A {task.status} task can't be completed.",
            {"status": task.status},
        )
    # Note: active-task offline completions merge even if non-status metadata changed (doc 18 §24),
    # while stale explicit PATCH/non-completion edits still reject with 409 VERSION_CONFLICT.
    _ = expected_version if expected_version is not None else body.version
    planned_before = task.remaining_minutes
    new_remaining, new_actual, _ = apply_work_to_effort(
        task.original_estimate_minutes,
        task.remaining_minutes,
        task.actual_minutes,
        body.actual_minutes,
        mark_completed=True,
    )
    task.status = "completed"
    task.remaining_minutes = new_remaining
    task.actual_minutes = new_actual
    task.completed_at = datetime.now(UTC)
    task.version += 1
    await db.flush()

    progress = await progress_service.record_progress(
        db,
        user_id,
        task_id=task.id,
        goal_id=task.goal_id,
        planned_minutes=planned_before,
        actual_minutes=body.actual_minutes,
        remaining_minutes=0,
        status="completed",
    )
    await progress_service.record_activity(
        db,
        user_id,
        "task_completed",
        task_id=task.id,
        goal_id=task.goal_id,
        metadata={"actual_minutes": body.actual_minutes},
    )
    from app.modules.rescheduling import service as rescheduling_service

    run = await rescheduling_service.trigger_for_mutation(
        db,
        user_id,
        reason="progress_changed",
        trigger_label=f"completed '{task.title}'",
    )
    return TaskCompleteOut(
        task=TaskOut.model_validate(task),
        progress=ProgressRecordOut.model_validate(progress),
        schedule_updated=run is not None,
    )


async def _transition_task(db: AsyncSession, user_id: UUID, task_id: UUID, target: str, activity: str) -> TaskActionOut:
    task = await get_task(db, user_id, task_id)
    if not domain.can_transition(task.status, target) or task.status == target:
        raise AppError(
            409,
            "INVALID_STATUS_TRANSITION",
            f"A {task.status} task can't become {target}.",
            {"status": target},
        )
    task.status = target
    task.completed_at = None
    task.version += 1
    await db.flush()
    await progress_service.record_activity(db, user_id, activity, task_id=task.id, goal_id=task.goal_id)
    from app.modules.rescheduling import service as rescheduling_service

    await rescheduling_service.trigger_for_mutation(
        db,
        user_id,
        reason="progress_changed",
        trigger_label=f"updated '{task.title}' status",
    )
    return TaskActionOut(task=TaskOut.model_validate(task))


async def pause_task(db: AsyncSession, user_id: UUID, task_id: UUID) -> TaskActionOut:
    return await _transition_task(db, user_id, task_id, "paused", "task_paused")


async def resume_task(db: AsyncSession, user_id: UUID, task_id: UUID) -> TaskActionOut:
    return await _transition_task(db, user_id, task_id, "in_progress", "task_resumed")


async def archive_task(db: AsyncSession, user_id: UUID, task_id: UUID) -> TaskActionOut:
    return await _transition_task(db, user_id, task_id, "archived", "task_archived")


async def delete_task(db: AsyncSession, user_id: UUID, task_id: UUID) -> None:
    await db.delete(await get_task(db, user_id, task_id))


# --- dependencies ---------------------------------------------------------------------------------------------------


async def list_dependencies(db: AsyncSession, user_id: UUID, task_id: UUID) -> list[TaskDependency]:
    await get_task(db, user_id, task_id)
    rows = await db.execute(
        select(TaskDependency)
        .where(TaskDependency.user_id == user_id, TaskDependency.task_id == task_id)
        .order_by(TaskDependency.created_at, TaskDependency.id)
    )
    return list(rows.scalars())


async def add_dependency(db: AsyncSession, user_id: UUID, task_id: UUID, body: DependencyCreate) -> TaskDependency:
    await get_task(db, user_id, task_id)
    await get_task(db, user_id, body.depends_on_task_id)
    if body.depends_on_task_id == task_id:
        raise _invalid("depends_on_task_id", "A task cannot depend on itself.")

    rows = (await db.execute(select(TaskDependency).where(TaskDependency.user_id == user_id))).scalars().all()
    edges: dict[UUID, list[UUID]] = {}
    for edge in rows:
        if edge.task_id == task_id and edge.depends_on_task_id == body.depends_on_task_id:
            raise AppError(409, "CONFLICT", "This dependency already exists.")
        edges.setdefault(edge.task_id, []).append(edge.depends_on_task_id)

    if prerequisites_create_cycle(edges, task_id, [body.depends_on_task_id]):
        raise AppError(
            409,
            "DEPENDENCY_CYCLE",
            "That dependency creates a cycle.",
            {"depends_on_task_id": str(body.depends_on_task_id)},
        )

    dep = TaskDependency(
        user_id=user_id,
        task_id=task_id,
        depends_on_task_id=body.depends_on_task_id,
        dependency_type=body.dependency_type,
    )
    db.add(dep)
    await db.flush()
    return dep


async def delete_dependency(db: AsyncSession, user_id: UUID, task_id: UUID, dependency_id: UUID) -> None:
    await get_task(db, user_id, task_id)
    dep = (
        await db.execute(
            select(TaskDependency).where(
                TaskDependency.id == dependency_id,
                TaskDependency.task_id == task_id,
                TaskDependency.user_id == user_id,
            )
        )
    ).scalar_one_or_none()
    if dep is None:
        raise AppError(404, DEPENDENCY_NOT_FOUND, "Dependency was not found.")
    await db.delete(dep)


# --- checklist ------------------------------------------------------------------------------------------------------


async def _checklist_rows(db: AsyncSession, user_id: UUID, task_id: UUID) -> list[TaskChecklistItem]:
    await get_task(db, user_id, task_id)
    rows = await db.execute(
        select(TaskChecklistItem)
        .where(TaskChecklistItem.user_id == user_id, TaskChecklistItem.task_id == task_id)
        .order_by(TaskChecklistItem.position, TaskChecklistItem.id)
    )
    return list(rows.scalars())


def _renumber(items: list[TaskChecklistItem]) -> None:
    for idx, item in enumerate(items):
        item.position = idx


async def list_checklist(db: AsyncSession, user_id: UUID, task_id: UUID) -> list[TaskChecklistItem]:
    return await _checklist_rows(db, user_id, task_id)


async def add_checklist_item(
    db: AsyncSession, user_id: UUID, task_id: UUID, body: ChecklistItemCreate
) -> TaskChecklistItem:
    existing = await _checklist_rows(db, user_id, task_id)
    if len(existing) >= MAX_CHECKLIST_ITEMS:
        raise _invalid("title", f"A task can have at most {MAX_CHECKLIST_ITEMS} checklist items.")
    pos = len(existing) if body.position is None else min(body.position, len(existing))
    item = TaskChecklistItem(
        user_id=user_id,
        task_id=task_id,
        title=body.title,
        subtitle=body.subtitle,
        completed=body.completed,
        position=pos,
    )
    existing.insert(pos, item)
    _renumber(existing)
    db.add(item)
    await db.flush()
    return item


async def update_checklist_item(
    db: AsyncSession, user_id: UUID, task_id: UUID, item_id: UUID, body: ChecklistItemUpdate
) -> TaskChecklistItem:
    items = await _checklist_rows(db, user_id, task_id)
    item = next((i for i in items if i.id == item_id), None)
    if item is None:
        raise AppError(404, CHECKLIST_NOT_FOUND, "Checklist item was not found.")
    changes = body.model_dump(exclude_unset=True)
    for key in ("title", "completed", "position"):
        if key in changes and changes[key] is None:
            raise _invalid(key, "Cannot be null.")
    new_pos = changes.pop("position", None)
    apply_changes(item, changes)
    if new_pos is not None:
        items.remove(item)
        items.insert(min(new_pos, len(items)), item)
        _renumber(items)
    await db.flush()
    return item


async def delete_checklist_item(db: AsyncSession, user_id: UUID, task_id: UUID, item_id: UUID) -> None:
    items = await _checklist_rows(db, user_id, task_id)
    item = next((i for i in items if i.id == item_id), None)
    if item is None:
        raise AppError(404, CHECKLIST_NOT_FOUND, "Checklist item was not found.")
    items.remove(item)
    await db.delete(item)
    _renumber(items)
    await db.flush()
