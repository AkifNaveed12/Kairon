from typing import Any

from fastapi import APIRouter, Depends, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.profile import service
from app.modules.profile.models import Profile
from app.modules.profile.schemas import ProfileOut, ProfileUpdate

router = APIRouter(tags=["profile"])


@router.get("/profile", response_model=ProfileOut)
async def get_profile(
    user: CurrentUser = Depends(limited("reads")), db: AsyncSession = Depends(get_session)
) -> Profile:
    return await service.get_profile(db, user.id)


@router.patch("/profile", response_model=ProfileOut)
async def update_profile(
    body: ProfileUpdate, user: CurrentUser = Depends(limited("writes")), db: AsyncSession = Depends(get_session)
) -> Profile:
    return await service.update_profile(db, user.id, body)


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
