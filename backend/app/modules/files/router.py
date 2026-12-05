from uuid import UUID

from fastapi import APIRouter, Depends, File, UploadFile
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.files import service
from app.modules.files.schemas import FileOut, SignedDownloadOut, SignedUploadIn, SignedUploadOut
from app.modules.files.storage import PrivateStorageClient, get_storage_client

router = APIRouter(prefix="/files", tags=["files"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)
StorageDep = Depends(get_storage_client)


@router.post("", status_code=201, response_model=FileOut)
async def upload_file(
    file: UploadFile = File(...),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
    storage: PrivateStorageClient = StorageDep,
) -> FileOut:
    return await service.upload_private_file(db, user.id, file, storage=storage)


@router.post("/upload-url", response_model=SignedUploadOut)
async def request_signed_upload_url(
    body: SignedUploadIn,
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
    storage: PrivateStorageClient = StorageDep,
) -> SignedUploadOut:
    return await service.create_signed_upload(db, user.id, body, storage=storage)


@router.get("/{file_id}/signed-url", response_model=SignedDownloadOut)
async def get_signed_download_url(
    file_id: UUID,
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
    storage: PrivateStorageClient = StorageDep,
) -> SignedDownloadOut:
    return await service.issue_signed_download_url(db, user.id, file_id, storage=storage)
