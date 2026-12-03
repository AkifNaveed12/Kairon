import logging
from typing import Any
from uuid import UUID

import httpx
from sqlalchemy import select, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.context import request_id_var
from app.core.errors import AppError
from app.modules.audit.models import AuditLog
from app.modules.jobs.models import Job
from app.modules.profile.models import Profile
from app.modules.profile.schemas import ProfileOut, ProfileUpdate

log = logging.getLogger(__name__)


async def get_profile(db: AsyncSession, user_id: UUID) -> Profile:
    # The auth.users trigger creates the row; this covers a missed trigger without a second code path.
    await db.execute(insert(Profile).values(id=user_id).on_conflict_do_nothing(index_elements=[Profile.id]))
    return (await db.execute(select(Profile).where(Profile.id == user_id))).scalar_one()


async def update_profile(db: AsyncSession, user_id: UUID, changes: ProfileUpdate) -> Profile:
    values = changes.model_dump(exclude_unset=True, exclude_none=True)
    profile = await get_profile(db, user_id)
    if values:
        await db.execute(update(Profile).where(Profile.id == user_id).values(**values))
        await db.refresh(profile)
    return profile


async def export_account(db: AsyncSession, user_id: UUID) -> dict[str, Any]:
    profile = await get_profile(db, user_id)
    jobs = (await db.execute(select(Job).where(Job.user_id == user_id).order_by(Job.created_at))).scalars()
    return {
        "profile": ProfileOut.model_validate(profile).model_dump(mode="json"),
        "jobs": [
            {"id": str(j.id), "type": j.type, "status": j.status, "created_at": j.created_at.isoformat()} for j in jobs
        ],
    }


async def delete_account(db: AsyncSession, user_id: UUID) -> None:
    """Deletes the auth user; `on delete cascade` from auth.users removes every app row in one statement."""
    settings = get_settings()
    key = settings.supabase_service_role_key
    try:
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.delete(
                f"{settings.supabase_base}/auth/v1/admin/users/{user_id}",
                headers={"apikey": key, "Authorization": f"Bearer {key}"},
            )
    except httpx.HTTPError:
        log.warning("auth admin delete unreachable")
        raise AppError(502, "AUTH_PROVIDER_UNAVAILABLE", "Couldn't delete the account right now. Try again.") from None
    if response.status_code not in (200, 204, 404):
        log.warning("auth admin delete failed", extra={"fields": {"status": response.status_code}})
        raise AppError(502, "AUTH_PROVIDER_UNAVAILABLE", "Couldn't delete the account right now. Try again.")
    # Written after the external call so no transaction is held open across it (planning.md §14.3).
    db.add(AuditLog(user_id=user_id, action="account.deleted", request_id=request_id_var.get()))
