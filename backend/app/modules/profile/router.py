from typing import Any

from fastapi import APIRouter, Depends, File, Header, Request, Response, UploadFile
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.files.storage import PrivateStorageClient, get_storage_client
from app.modules.profile import avatar, service
from app.modules.profile.models import Profile
from app.modules.profile.schemas import ProfileOut, ProfileUpdate
from app.shared.sync import resolve_expected_version, run_idempotent

router = APIRouter(tags=["profile"])


@router.get("/profile", response_model=ProfileOut)
async def get_profile(
    user: CurrentUser = Depends(limited("reads")), db: AsyncSession = Depends(get_session)
) -> Profile:
    return await service.get_profile(db, user.id)


@router.patch("/profile", response_model=ProfileOut)
async def update_profile(
    body: ProfileUpdate,
    request: Request,
    if_match: str | None = Header(default=None, alias="If-Match"),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Depends(limited("writes")),
    db: AsyncSession = Depends(get_session),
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
        fn=lambda: service.update_profile(db, user.id, body, expected_version=expected),
        serialize=lambda p: ProfileOut.model_validate(p).model_dump(mode="json"),
    )


@router.get("/profile/avatar", response_model=avatar.AvatarOut)
async def get_avatar(
    user: CurrentUser = Depends(limited("reads")),
    db: AsyncSession = Depends(get_session),
    storage: PrivateStorageClient = Depends(get_storage_client),
) -> avatar.AvatarOut:
    """A displayable URL for the profile photo (signed for an uploaded one), or null."""
    return await avatar.get_avatar(db, user.id, storage=storage)


@router.put("/profile/avatar", response_model=avatar.AvatarOut)
async def put_avatar(
    file: UploadFile = File(...),
    user: CurrentUser = Depends(limited("writes")),
    db: AsyncSession = Depends(get_session),
    storage: PrivateStorageClient = Depends(get_storage_client),
) -> avatar.AvatarOut:
    """Replaces the profile photo with a PNG/JPEG up to 5 MB."""
    return await avatar.set_avatar(db, user.id, file, storage=storage)


@router.delete("/profile/avatar", status_code=204)
async def delete_avatar(
    user: CurrentUser = Depends(limited("writes")),
    db: AsyncSession = Depends(get_session),
    storage: PrivateStorageClient = Depends(get_storage_client),
) -> Response:
    await avatar.remove_avatar(db, user.id, storage=storage)
    return Response(status_code=204)


@router.get("/account/export")
async def export_account(
    user: CurrentUser = Depends(limited("auth")), db: AsyncSession = Depends(get_session)
) -> dict[str, Any]:
    return await service.export_account(db, user.id)


@router.delete("/account", status_code=204)
async def delete_account(
    user: CurrentUser = Depends(limited("auth")), db: AsyncSession = Depends(get_session)
) -> Response:
    await service.delete_account(db, user.id)
    return Response(status_code=204)
