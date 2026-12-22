from typing import Any
from uuid import UUID

from fastapi import APIRouter, BackgroundTasks, Depends, Query, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session, get_sessionmaker
from app.core.errors import AppError
from app.core.rate_limit import limited
from app.modules.ai.providers.router import ModelRouter, get_model_router
from app.modules.files.models import StoredFile
from app.modules.files.storage import PrivateStorageClient, get_storage_client
from app.modules.goals.models import Goal
from app.modules.jobs import service as jobs_service
from app.modules.resources import importer, service
from app.modules.resources.schemas import (
    LinksUpdate,
    ResourceCreate,
    ResourceImportIn,
    ResourceImportOut,
    ResourceOut,
    ResourceType,
    ResourceUpdate,
)
from app.shared.ownership import get_owned
from app.shared.pagination import PageParams, page_params
from app.workers.runner import process_job_in_background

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


@router.post("/import", response_model=ResourceImportOut)
async def import_resources(
    body: ResourceImportIn,
    background_tasks: BackgroundTasks,
    response: Response,
    user: CurrentUser = Writes,
    storage: PrivateStorageClient = Depends(get_storage_client),
    ai_router: ModelRouter = Depends(get_model_router),
) -> ResourceImportOut:
    """S08 bulk import. Pasted text is saved at once; a PDF/image is read in a background job (poll GET /jobs/{id})."""
    if (body.text is None) == (body.file_id is None):
        raise AppError(422, "VALIDATION_ERROR", "Paste links or attach one file.")
    if body.text is not None:
        async with get_sessionmaker().begin() as db:
            result = await importer.import_from_text(db, user.id, body.text, body.goal_id)
        return ResourceImportOut(status="completed", **result)

    file_id = body.file_id
    assert file_id is not None  # noqa: S101 — exactly one of text/file_id, checked above
    async with get_sessionmaker().begin() as db:
        stored = await get_owned(db, StoredFile, file_id, user.id, "FILE_NOT_FOUND")
        if stored.status == "deleted":
            raise AppError(422, "VALIDATION_ERROR", "That file is no longer available.")
        if body.goal_id is not None:
            await get_owned(db, Goal, body.goal_id, user.id, "GOAL_NOT_FOUND")
        job = await jobs_service.enqueue(
            db,
            user.id,
            importer.JOB_TYPE,
            {"file_id": str(file_id), "goal_id": str(body.goal_id) if body.goal_id else None},
        )
        job_id = job.id
    response.status_code = 202
    background_tasks.add_task(process_job_in_background, job_id, storage=storage, ai_router=ai_router)
    return ResourceImportOut(status="queued", job_id=job_id)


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
