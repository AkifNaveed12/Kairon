from datetime import datetime
from typing import Any
from uuid import UUID

from fastapi import APIRouter, Body, Depends, Header, Query, Request, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.progress import service as progress_service
from app.modules.tasks import service
from app.modules.tasks.models import Task, TaskChecklistItem, TaskDependency
from app.modules.tasks.schemas import (
    ChecklistItemCreate,
    ChecklistItemOut,
    ChecklistItemUpdate,
    DependencyCreate,
    DependencyListOut,
    DependencyOut,
    TaskActionOut,
    TaskComplete,
    TaskCreate,
    TaskOut,
    TaskStatus,
    TaskUpdate,
)
from app.shared.pagination import PageParams, page_params
from app.shared.sync import resolve_expected_version, run_idempotent

router = APIRouter(prefix="/tasks", tags=["tasks"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("")
async def list_tasks(
    goal_id: UUID | None = None,
    roadmap_item_id: UUID | None = None,
    status: list[TaskStatus] | None = Query(None),
    updated_since: datetime | None = None,
    params: PageParams = Depends(page_params),
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> dict[str, Any]:
    """Newest first; archived tasks included only when `status=archived` or `updated_since` is supplied."""
    return await service.list_tasks(
        db,
        user.id,
        params,
        goal_id=goal_id,
        roadmap_item_id=roadmap_item_id,
        status=list(status) if status else None,
        updated_since=updated_since,
    )


@router.post("", status_code=201, response_model=TaskOut)
async def create_task(
    body: TaskCreate,
    request: Request,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="POST",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=201,
        fn=lambda: service.create_task(db, user.id, body),
        serialize=lambda t: TaskOut.model_validate(t).model_dump(mode="json"),
    )


@router.get("/{task_id}", response_model=TaskOut)
async def get_task(task_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> Task:
    return await service.get_task(db, user.id, task_id)


@router.patch("/{task_id}", response_model=TaskOut)
async def update_task(
    task_id: UUID,
    body: TaskUpdate,
    request: Request,
    if_match: str | None = Header(default=None, alias="If-Match"),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    expected = resolve_expected_version(body.version, if_match)
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="PATCH",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=200,
        fn=lambda: service.update_task(db, user.id, task_id, body, expected_version=expected),
        serialize=lambda t: TaskOut.model_validate(t).model_dump(mode="json"),
    )


@router.delete("/{task_id}", status_code=204)
async def delete_task(task_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> Response:
    await service.delete_task(db, user.id, task_id)
    return Response(status_code=204)


@router.post("/{task_id}/complete")
async def complete_task(
    task_id: UUID,
    request: Request,
    body: TaskComplete = Body(default_factory=TaskComplete),
    if_match: str | None = Header(default=None, alias="If-Match"),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    expected = resolve_expected_version(body.version, if_match)
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="POST",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=200,
        fn=lambda: service.complete_task(db, user.id, task_id, body, expected_version=expected),
    )


@router.post("/{task_id}/pause")
async def pause_task(task_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> TaskActionOut:
    return await service.pause_task(db, user.id, task_id)


@router.post("/{task_id}/resume")
async def resume_task(task_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> TaskActionOut:
    return await service.resume_task(db, user.id, task_id)


@router.post("/{task_id}/archive")
async def archive_task(task_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> TaskActionOut:
    return await service.archive_task(db, user.id, task_id)


@router.get("/{task_id}/dependencies")
async def list_dependencies(task_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> DependencyListOut:
    deps = await service.list_dependencies(db, user.id, task_id)
    return DependencyListOut(dependencies=[DependencyOut.model_validate(d) for d in deps])


@router.post("/{task_id}/dependencies", status_code=201, response_model=DependencyOut)
async def add_dependency(
    task_id: UUID, body: DependencyCreate, user: CurrentUser = Writes, db: AsyncSession = Db
) -> TaskDependency:
    return await service.add_dependency(db, user.id, task_id, body)


@router.delete("/{task_id}/dependencies/{dependency_id}", status_code=204)
async def delete_dependency(
    task_id: UUID, dependency_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db
) -> Response:
    await service.delete_dependency(db, user.id, task_id, dependency_id)
    return Response(status_code=204)


@router.get("/{task_id}/checklist", response_model=list[ChecklistItemOut])
async def list_checklist(task_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> list[TaskChecklistItem]:
    return await service.list_checklist(db, user.id, task_id)


@router.post("/{task_id}/checklist", status_code=201, response_model=ChecklistItemOut)
async def add_checklist_item(
    task_id: UUID,
    body: ChecklistItemCreate,
    request: Request,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="POST",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=201,
        fn=lambda: service.add_checklist_item(db, user.id, task_id, body),
        serialize=lambda item: ChecklistItemOut.model_validate(item).model_dump(mode="json"),
    )


@router.patch("/{task_id}/checklist/{item_id}", response_model=ChecklistItemOut)
async def update_checklist_item(
    task_id: UUID,
    item_id: UUID,
    body: ChecklistItemUpdate,
    request: Request,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="PATCH",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=200,
        fn=lambda: service.update_checklist_item(db, user.id, task_id, item_id, body),
        serialize=lambda item: ChecklistItemOut.model_validate(item).model_dump(mode="json"),
    )


@router.delete("/{task_id}/checklist/{item_id}", status_code=204)
async def delete_checklist_item(
    task_id: UUID, item_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db
) -> Response:
    await service.delete_checklist_item(db, user.id, task_id, item_id)
    return Response(status_code=204)


@router.get("/{task_id}/progress")
async def list_task_progress(
    task_id: UUID,
    params: PageParams = Depends(page_params),
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> dict[str, Any]:
    return await progress_service.list_task_progress(db, user.id, task_id, params)
