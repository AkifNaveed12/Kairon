"""Profile photo: a private PNG/JPEG in the uploads bucket, shown through short-lived signed links.

`profiles.avatar_url` holds either a provider URL (Google sets one at sign-up) or `storage:<file id>` for an uploaded
photo. The photo is a normal `files` row, so account deletion already removes it from storage.
"""

import logging
from uuid import UUID

from fastapi import UploadFile
from pydantic import BaseModel
from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.errors import AppError
from app.modules.files.models import StoredFile
from app.modules.files.service import safe_storage_key, validate_timetable_upload
from app.modules.files.storage import PrivateStorageClient
from app.modules.profile.models import Profile

log = logging.getLogger(__name__)

AVATAR_MAX_BYTES = 5 * 1024 * 1024
AVATAR_URL_SECONDS = 3600
_PREFIX = "storage:"
_IMAGE_MIMES = {"image/png", "image/jpeg"}


class AvatarOut(BaseModel):
    url: str | None
    expires_in: int | None = None


def _stored_file_id(avatar_url: str | None) -> UUID | None:
    if avatar_url and avatar_url.startswith(_PREFIX):
        try:
            return UUID(avatar_url.removeprefix(_PREFIX))
        except ValueError:
            return None
    return None


async def _profile(db: AsyncSession, user_id: UUID) -> Profile:
    return (await db.execute(select(Profile).where(Profile.id == user_id))).scalar_one()


async def get_avatar(db: AsyncSession, user_id: UUID, *, storage: PrivateStorageClient) -> AvatarOut:
    profile = await _profile(db, user_id)
    file_id = _stored_file_id(profile.avatar_url)
    if file_id is None:
        return AvatarOut(url=profile.avatar_url or None)
    path = (
        await db.execute(select(StoredFile.storage_path).where(StoredFile.id == file_id, StoredFile.user_id == user_id))
    ).scalar_one_or_none()
    if path is None:
        return AvatarOut(url=None)
    signed = await storage.create_signed_download_url(
        get_settings().storage_bucket_uploads, path, expires_in=AVATAR_URL_SECONDS
    )
    return AvatarOut(url=signed, expires_in=AVATAR_URL_SECONDS)


async def _drop_stored(db: AsyncSession, user_id: UUID, avatar_url: str | None, storage: PrivateStorageClient) -> None:
    file_id = _stored_file_id(avatar_url)
    if file_id is None:
        return
    path = (
        await db.execute(
            delete(StoredFile)
            .where(StoredFile.id == file_id, StoredFile.user_id == user_id)
            .returning(StoredFile.storage_path)
        )
    ).scalar_one_or_none()
    if path:
        try:
            await storage.delete_objects(get_settings().storage_bucket_uploads, [path])
        except Exception:
            log.warning("old avatar object cleanup failed")  # the row is gone; an orphan object holds no reference


async def set_avatar(
    db: AsyncSession, user_id: UUID, upload: UploadFile, *, storage: PrivateStorageClient
) -> AvatarOut:
    raw = await upload.read(AVATAR_MAX_BYTES + 1)
    if len(raw) > AVATAR_MAX_BYTES:
        raise AppError(413, "PAYLOAD_TOO_LARGE", "Photo must be 5 MB or smaller.")
    mime, ext, sha = validate_timetable_upload(upload.filename, upload.content_type, raw)
    if mime not in _IMAGE_MIMES:
        raise AppError(415, "UNSUPPORTED_MEDIA_TYPE", "Choose a PNG or JPEG photo.")
    profile = await _profile(db, user_id)
    path = safe_storage_key(user_id, ext)
    row = StoredFile(user_id=user_id, storage_path=path, mime=mime, size=len(raw), sha256=sha, status="pending_upload")
    db.add(row)
    await db.flush()
    signed_url, _ = await storage.create_signed_upload_url(get_settings().storage_bucket_uploads, path)
    await storage.upload_with_signed_url(signed_url, raw, mime=mime)
    row.status = "uploaded"
    old = profile.avatar_url
    profile.avatar_url = f"{_PREFIX}{row.id}"
    profile.version += 1
    await db.flush()
    await _drop_stored(db, user_id, old, storage)
    return await get_avatar(db, user_id, storage=storage)


async def remove_avatar(db: AsyncSession, user_id: UUID, *, storage: PrivateStorageClient) -> None:
    profile = await _profile(db, user_id)
    old = profile.avatar_url
    if old is None:
        return
    profile.avatar_url = None
    profile.version += 1
    await db.flush()
    await _drop_stored(db, user_id, old, storage)
