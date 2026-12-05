from dataclasses import asdict
from datetime import UTC, datetime, timedelta
from decimal import Decimal
from typing import Any
from uuid import UUID
from zoneinfo import ZoneInfo

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.modules.personalization.domain import MAX_LOOKBACK_DAYS, SessionObservation, compute_personalization
from app.modules.personalization.models import PersonalizationProfile, PersonalizationProposal
from app.modules.personalization.schemas import (
    BehaviorSignalOut,
    PersonalizationStateOut,
    ProposalDecisionOut,
    ProposalOut,
)
from app.modules.profile import service as profile_service
from app.modules.profile.preferences import PlanningPreferences
from app.modules.profile.schemas import ProfileUpdate
from app.modules.progress.models import ProgressRecord
from app.modules.scheduling.models import ScheduleBlock
from app.shared.ownership import get_owned

PROPOSAL_NOT_FOUND = "PERSONALIZATION_PROPOSAL_NOT_FOUND"


async def _ensure_profile_row(db: AsyncSession, user_id: UUID) -> PersonalizationProfile:
    row = await db.get(PersonalizationProfile, user_id)
    if row is None:
        stmt = (
            pg_insert(PersonalizationProfile).values(user_id=user_id).on_conflict_do_nothing(index_elements=["user_id"])
        )
        await db.execute(stmt)
        await db.flush()
        row = await db.get(PersonalizationProfile, user_id)
        if row is None:
            raise AppError(500, "INTERNAL_ERROR", "Personalization profile missing.")
    return row


async def get_scheduler_bias(db: AsyncSession, user_id: UUID) -> tuple[bool, str | None, str | None]:
    """Lightweight read for `scheduling.service.build_context` (respects opt-out immediately)."""
    row = await db.get(PersonalizationProfile, user_id)
    if row is None or not row.enabled:
        return False, None, None
    return True, row.preferred_window, row.window_confidence


async def get_state(db: AsyncSession, user_id: UUID) -> PersonalizationStateOut:
    row = await _ensure_profile_row(db, user_id)
    proposals = (
        await db.execute(
            select(PersonalizationProposal)
            .where(PersonalizationProposal.user_id == user_id, PersonalizationProposal.status == "pending")
            .order_by(PersonalizationProposal.created_at.desc())
        )
    ).scalars()
    return PersonalizationStateOut(
        enabled=row.enabled,
        preferred_window=row.preferred_window,
        window_confidence=row.window_confidence,
        effective_session_minutes=row.effective_session_minutes,
        estimate_bias_ratio=float(row.estimate_bias_ratio) if row.estimate_bias_ratio is not None else None,
        completion_rate=float(row.completion_rate) if row.completion_rate is not None else None,
        sample_count=row.sample_count,
        signals=[BehaviorSignalOut.model_validate(s) for s in (row.signals or [])],
        proposals=[ProposalOut.model_validate(p) for p in proposals],
        last_computed_at=row.last_computed_at,
    )


async def set_enabled(db: AsyncSession, user_id: UUID, *, enabled: bool) -> PersonalizationStateOut:
    row = await _ensure_profile_row(db, user_id)
    row.enabled = enabled
    await db.flush()
    return await get_state(db, user_id)


async def recompute(db: AsyncSession, user_id: UUID, *, now: datetime | None = None) -> PersonalizationStateOut:
    current = now or datetime.now(UTC)
    row = await _ensure_profile_row(db, user_id)
    if not row.enabled:
        return await get_state(db, user_id)

    profile = await profile_service.get_profile(db, user_id)
    tz = ZoneInfo(profile.timezone)
    prefs = PlanningPreferences.from_raw(profile.preferences)
    cutoff = current - timedelta(days=MAX_LOOKBACK_DAYS)

    # Pull recent ProgressRecord outcomes + missed/skipped ScheduleBlock rows (deduped by block id).
    progress_rows = (
        (
            await db.execute(
                select(ProgressRecord)
                .where(ProgressRecord.user_id == user_id, ProgressRecord.recorded_at >= cutoff)
                .order_by(ProgressRecord.recorded_at.desc())
                .limit(400)
            )
        )
        .scalars()
        .all()
    )
    seen_blocks: set[UUID] = set()
    observations: list[SessionObservation] = []
    for p in progress_rows:
        if p.schedule_block_id is not None:
            seen_blocks.add(p.schedule_block_id)
        observations.append(
            SessionObservation(
                occurred_at=p.recorded_at,
                planned_minutes=p.planned_minutes,
                actual_minutes=p.actual_minutes,
                status=p.status,
            )
        )

    missed_blocks = (
        await db.execute(
            select(ScheduleBlock)
            .where(
                ScheduleBlock.user_id == user_id,
                ScheduleBlock.end_at >= cutoff,
                ScheduleBlock.end_at <= current,
                ScheduleBlock.status.in_(("missed", "skipped")),
            )
            .order_by(ScheduleBlock.end_at.desc())
            .limit(200)
        )
    ).scalars()
    for blk in missed_blocks:
        if blk.id in seen_blocks:
            continue
        planned_mins = max(1, int((blk.end_at - blk.start_at).total_seconds() // 60))
        observations.append(
            SessionObservation(
                occurred_at=blk.end_at,
                planned_minutes=planned_mins,
                actual_minutes=0,
                status=blk.status,
            )
        )

    result = compute_personalization(observations, prefs, tz, current)
    row.preferred_window = result.preferred_window
    row.window_confidence = result.window_confidence
    row.effective_session_minutes = result.effective_session_minutes
    row.estimate_bias_ratio = (
        Decimal(f"{result.estimate_bias_ratio:.2f}") if result.estimate_bias_ratio is not None else None
    )
    row.completion_rate = Decimal(f"{result.completion_rate:.3f}") if result.completion_rate is not None else None
    row.sample_count = result.sample_count
    row.signals = [asdict(s) for s in result.signals]
    row.last_computed_at = current

    for prop in result.proposals:
        stmt = (
            pg_insert(PersonalizationProposal)
            .values(
                user_id=user_id,
                category=prop.category,
                title=prop.title,
                explanation=prop.explanation,
                recommended_patch=prop.recommended_patch,
                evidence=prop.evidence,
                status="pending",
                dedupe_key=prop.dedupe_key,
            )
            .on_conflict_do_nothing(index_elements=["user_id", "dedupe_key"])
        )
        await db.execute(stmt)

    await db.flush()
    return await get_state(db, user_id)


async def decide_proposal(db: AsyncSession, user_id: UUID, proposal_id: UUID, *, accept: bool) -> ProposalDecisionOut:
    row = await get_owned(db, PersonalizationProposal, proposal_id, user_id, PROPOSAL_NOT_FOUND)
    if row.status != "pending":
        raise AppError(409, "PROPOSAL_ALREADY_DECIDED", "This suggestion has already been reviewed.")
    applied = False
    if accept:
        patch: dict[str, Any] = {}
        raw_patch = row.recommended_patch or {}
        if isinstance(raw_patch.get("preferred_session_minutes"), int):
            patch["preferred_session_minutes"] = raw_patch["preferred_session_minutes"]
        if isinstance(raw_patch.get("normal_day_minutes"), int):
            patch["normal_day_minutes"] = raw_patch["normal_day_minutes"]
        if patch:
            await profile_service.update_profile(db, user_id, ProfileUpdate.model_validate({"preferences": patch}))
            applied = True
        row.status = "accepted"
    else:
        row.status = "rejected"
    row.decided_at = datetime.now(UTC)
    await db.flush()
    return ProposalDecisionOut(proposal=ProposalOut.model_validate(row), applied_to_preferences=applied)
