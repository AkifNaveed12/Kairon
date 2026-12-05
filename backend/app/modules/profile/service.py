import logging
from typing import Any
from uuid import UUID

import httpx
from fastapi.encoders import jsonable_encoder
from sqlalchemy import select, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.cache import app_cache
from app.core.config import get_settings
from app.core.context import request_id_var
from app.core.errors import AppError
from app.modules.ai.models import AIInteraction, AIProposal
from app.modules.analytics.models import DailyAnalyticsSnapshot
from app.modules.audit.models import AuditLog
from app.modules.availability.models import AvailabilityRule
from app.modules.calendar.models import CalendarEvent
from app.modules.files.models import StoredFile
from app.modules.files.storage import get_storage_client
from app.modules.focus_sessions.models import FocusSession
from app.modules.goals.models import Goal
from app.modules.integrations.models import GitHubRepoLink, Integration, IntegrationImport
from app.modules.jobs.models import Job
from app.modules.notifications.models import Notification, NotificationPreferences
from app.modules.personalization.models import PersonalizationProfile, PersonalizationProposal
from app.modules.profile.models import Profile
from app.modules.profile.preferences import PlanningPreferences, validate_preferences
from app.modules.profile.schemas import ProfileOut, ProfileUpdate
from app.modules.progress.models import ActivityRecord, ProgressRecord
from app.modules.resources.models import Resource, ResourceLink
from app.modules.roadmaps.models import Roadmap, RoadmapItem, RoadmapItemPrerequisite
from app.modules.scheduling.models import ScheduleBlock, ScheduleChange, ScheduleRun
from app.modules.tasks.models import Task, TaskChecklistItem, TaskDependency
from app.modules.timetable_import.models import TimetableImport
from app.modules.weekly_targets.models import WeeklyTarget

log = logging.getLogger(__name__)


async def get_profile(db: AsyncSession, user_id: UUID) -> Profile:
    # The auth.users trigger creates the row; this covers a missed trigger without a second code path.
    await db.execute(insert(Profile).values(id=user_id).on_conflict_do_nothing(index_elements=[Profile.id]))
    return (await db.execute(select(Profile).where(Profile.id == user_id))).scalar_one()


async def update_profile(
    db: AsyncSession, user_id: UUID, changes: ProfileUpdate, *, expected_version: int | None = None
) -> Profile:
    values = changes.model_dump(exclude_unset=True, exclude_none=True)
    body_version = values.pop("version", None)
    effective_expected = expected_version if expected_version is not None else body_version
    profile = await get_profile(db, user_id)
    if effective_expected is not None and effective_expected != profile.version:
        raise AppError(
            409,
            "VERSION_CONFLICT",
            "Your preferences changed elsewhere. Refresh and try again.",
            {"server_version": str(profile.version)},
        )
    prefs_changed = False
    if "preferences" in values:
        merged_raw = {**PlanningPreferences.from_raw(profile.preferences).to_dict(), **values["preferences"]}
        merged_prefs = PlanningPreferences.from_raw(merged_raw)
        errors = validate_preferences(merged_prefs)
        if errors:
            raise AppError(422, "VALIDATION_ERROR", "Conflicting planning preferences.", errors)
        values["preferences"] = merged_prefs.to_dict()
        prefs_changed = values["preferences"] != PlanningPreferences.from_raw(profile.preferences).to_dict()
    if values:
        values["version"] = profile.version + 1
        await db.execute(update(Profile).where(Profile.id == user_id).values(**values))
        await db.refresh(profile)
        app_cache.invalidate_user(user_id)
    if prefs_changed:
        from app.modules.rescheduling import service as rescheduling_service

        await rescheduling_service.trigger_for_mutation(
            db,
            user_id,
            reason="availability_changed",
            trigger_label="updated planning preferences",
        )
        await db.refresh(profile)
    return profile


_EXPORTED = (
    AvailabilityRule,
    CalendarEvent,
    Goal,
    Roadmap,
    RoadmapItem,
    RoadmapItemPrerequisite,
    Resource,
    ResourceLink,
    WeeklyTarget,
    Task,
    TaskDependency,
    TaskChecklistItem,
    FocusSession,
    ProgressRecord,
    ActivityRecord,
    ScheduleRun,
    ScheduleBlock,
    ScheduleChange,
    Job,
    AIInteraction,
    AIProposal,
    StoredFile,
    TimetableImport,
    GitHubRepoLink,
    IntegrationImport,
    Notification,
    NotificationPreferences,
    PersonalizationProfile,
    PersonalizationProposal,
    DailyAnalyticsSnapshot,
)


async def export_account(db: AsyncSession, user_id: UUID) -> dict[str, Any]:
    profile = await get_profile(db, user_id)
    jobs = (await db.execute(select(Job).where(Job.user_id == user_id).order_by(Job.created_at))).scalars()
    integrations = (await db.execute(select(Integration).where(Integration.user_id == user_id))).scalars()
    return {
        "profile": ProfileOut.model_validate(profile).model_dump(mode="json"),
        "jobs": [
            {"id": str(j.id), "type": j.type, "status": j.status, "created_at": j.created_at.isoformat()} for j in jobs
        ],
        "integrations": [
            {
                "provider": i.provider,
                "status": i.status,
                "external_account_id": i.external_account_id,
                "last_sync_at": i.last_sync_at.isoformat() if i.last_sync_at else None,
            }
            for i in integrations
        ],
        **{model.__tablename__: await _rows(db, model, user_id) for model in _EXPORTED},
    }


async def _rows(db: AsyncSession, model: Any, user_id: UUID) -> list[dict[str, Any]]:
    """Every column of the user's rows, JSON-ready (uuid/datetime → str)."""
    rows = (await db.execute(select(model.__table__).where(model.user_id == user_id))).mappings()
    return [jsonable_encoder(dict(r)) for r in rows]


async def delete_account(db: AsyncSession, user_id: UUID) -> None:
    """Deletes the auth user; `on delete cascade` from auth.users removes every app row in one statement."""
    settings = get_settings()
    key = settings.supabase_service_role_key
    storage_paths = list(
        (await db.execute(select(StoredFile.storage_path).where(StoredFile.user_id == user_id))).scalars()
    )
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
    if storage_paths:
        try:
            await get_storage_client().delete_objects(settings.storage_bucket_uploads, storage_paths)
        except Exception:
            log.warning("storage cleanup failed after account delete")
    # Written after the external call so no transaction is held open across it (planning.md §14.3).
    db.add(AuditLog(user_id=user_id, action="account.deleted", request_id=request_id_var.get()))
    app_cache.invalidate_user(user_id)
