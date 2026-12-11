from typing import Any
from uuid import UUID

from fastapi import APIRouter, BackgroundTasks, Body, Depends, File, Form, Header, Request, Response, UploadFile
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session, get_sessionmaker
from app.core.rate_limit import limited
from app.modules.ai.providers.router import ModelRouter, get_model_router
from app.modules.files.storage import PrivateStorageClient, get_storage_client
from app.modules.timetable_import import service
from app.modules.timetable_import.schemas import (
    TimetableConfirmIn,
    TimetableImportByFileIn,
    TimetableImportOut,
)
from app.shared.sync import run_idempotent
from app.workers.runner import process_job_in_background

router = APIRouter(prefix="/timetable", tags=["timetable"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)
StorageDep = Depends(get_storage_client)
RouterDep = Depends(get_model_router)


@router.post("/import", response_model=TimetableImportOut)
async def start_timetable_import(
    background_tasks: BackgroundTasks,
    response: Response,
    file: UploadFile | None = File(default=None),
    replace: bool = Form(default=False),
    user: CurrentUser = Writes,
    storage: PrivateStorageClient = StorageDep,
    ai_router: ModelRouter = RouterDep,
) -> TimetableImportOut:
    async with get_sessionmaker().begin() as db:
        out = await service.start_import_from_upload(
            db, user.id, upload=file, storage=storage, replace_previous=replace
        )
    if out.status == "processing" and out.job_id is not None:
        response.status_code = 202
        background_tasks.add_task(process_job_in_background, out.job_id, storage=storage, ai_router=ai_router)
    return out


@router.post("/import-file", response_model=TimetableImportOut)
async def start_timetable_import_from_file_id(
    body: TimetableImportByFileIn,
    background_tasks: BackgroundTasks,
    response: Response,
    user: CurrentUser = Writes,
    storage: PrivateStorageClient = StorageDep,
    ai_router: ModelRouter = RouterDep,
) -> TimetableImportOut:
    """Starts extraction from a file previously uploaded to the signed private Storage URL."""
    async with get_sessionmaker().begin() as db:
        out = await service.start_import_from_upload(db, user.id, file_id=body.file_id, storage=storage)
    if out.status == "processing" and out.job_id is not None:
        response.status_code = 202
        background_tasks.add_task(process_job_in_background, out.job_id, storage=storage, ai_router=ai_router)
    return out


@router.get("/imports/{import_id}", response_model=TimetableImportOut)
async def get_timetable_import(
    import_id: UUID,
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> TimetableImportOut:
    return await service.get_import(db, user.id, import_id)


@router.post("/imports/{import_id}/confirm")
async def confirm_timetable_import(
    import_id: UUID,
    request: Request,
    body: TimetableConfirmIn = Body(default_factory=TimetableConfirmIn),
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
        status_code=200,
        fn=lambda: service.confirm_import(db, user.id, import_id, body),
    )


@router.post("/imports/{import_id}/reject", response_model=TimetableImportOut)
async def reject_timetable_import(
    import_id: UUID,
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> TimetableImportOut:
    return await service.reject_import(db, user.id, import_id)
