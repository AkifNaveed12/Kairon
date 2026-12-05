import time as pytime
from datetime import UTC, datetime, time, timedelta
from typing import Any
from uuid import UUID
from zoneinfo import ZoneInfo

from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.telemetry import app_metrics
from app.modules.availability.domain import Rule, free_windows
from app.modules.availability.models import AvailabilityRule
from app.modules.calendar import service as calendar_service
from app.modules.goals.models import Goal
from app.modules.personalization import service as personalization_service
from app.modules.profile import service as profile_service
from app.modules.profile.models import Profile
from app.modules.profile.preferences import PlanningPreferences, sleep_rules_for_preferences
from app.modules.scheduling.engine import allocator, validator
from app.modules.scheduling.engine.types import LockedBlock, PlanningContext, TaskCandidate, context_hash
from app.modules.scheduling.models import ScheduleBlock, ScheduleChange, ScheduleRun
from app.modules.scheduling.schemas import (
    FixedOccurrenceOut,
    ScheduleBlockOut,
    ScheduleGenerateOut,
    ScheduleOut,
    ScheduleRunOut,
    ScheduleSummaryOut,
    ScheduleWarningOut,
    ScheduleWindowOut,
)
from app.modules.tasks.models import Task, TaskDependency
from app.shared.ownership import get_owned
from app.shared.time import local_date, local_datetime

RUN_NOT_FOUND = "SCHEDULE_RUN_NOT_FOUND"
BLOCK_NOT_FOUND = "SCHEDULE_BLOCK_NOT_FOUND"
MAX_WINDOW = timedelta(days=31)


def _validate_window(start: datetime, end: datetime) -> None:
    if end <= start or (end - start) > MAX_WINDOW:
        raise AppError(422, "INVALID_RANGE", "Planning window must be positive and at most 31 days.")


async def _user_tz(db: AsyncSession, user_id: UUID) -> ZoneInfo:
    return ZoneInfo((await profile_service.get_profile(db, user_id)).timezone)


async def lock_profile(db: AsyncSession, user_id: UUID) -> Profile:
    """Lock the user's profile row to serialize concurrent schedule mutations safely."""
    await profile_service.get_profile(db, user_id)
    return (await db.execute(select(Profile).where(Profile.id == user_id).with_for_update())).scalar_one()


def default_window(tz: ZoneInfo, now: datetime | None = None) -> tuple[datetime, datetime]:
    current = now or datetime.now(UTC)
    today_midnight = local_datetime(local_date(current, tz), time.min, tz)
    # Start on the next clean 5-minute mark if we're already inside today so blocks never land in the past.
    mins = current.minute
    rem = (5 - (mins % 5)) % 5
    rounded_now = current.replace(second=0, microsecond=0) + timedelta(minutes=rem)
    return max(today_midnight, rounded_now), today_midnight + timedelta(days=7)


async def effective_rules(db: AsyncSession, user_id: UUID, prefs: PlanningPreferences) -> list[Rule]:
    """Load user availability rules, filling default sleep rules from preferences when absent."""
    rule_rows = (await db.execute(select(AvailabilityRule).where(AvailabilityRule.user_id == user_id))).scalars()
    rules = [
        Rule(r.weekday, r.start_time, r.end_time, r.kind, r.valid_from, r.valid_until, r.is_active) for r in rule_rows
    ]
    if not any(r.kind == "sleep" and r.is_active for r in rules):
        rules.extend(sleep_rules_for_preferences(prefs))
    return rules


async def build_context(
    db: AsyncSession,
    user_id: UUID,
    window_start: datetime,
    window_end: datetime,
    *,
    tz: ZoneInfo | None = None,
    now: datetime | None = None,
) -> PlanningContext:
    profile = await profile_service.get_profile(db, user_id)
    zone = tz or ZoneInfo(profile.timezone)
    prefs = PlanningPreferences.from_raw(profile.preferences)
    current = now or datetime.now(UTC)
    first_day = local_date(window_start, zone)
    last_day = local_date(window_end - timedelta(seconds=1), zone)

    rules = await effective_rules(db, user_id, prefs)
    fixed = await calendar_service.occurrences(
        db,
        user_id,
        window_start - timedelta(days=1),
        window_end + timedelta(days=1),
        fixed_only=True,
    )
    free = free_windows(rules, [(o.start_at, o.end_at) for o in fixed], zone, first_day, last_day)

    protected_rows = (
        await db.execute(
            select(ScheduleBlock).where(
                ScheduleBlock.user_id == user_id,
                ScheduleBlock.start_at < window_end,
                ScheduleBlock.end_at > window_start,
                ScheduleBlock.status != "cancelled",
                (
                    ScheduleBlock.is_locked.is_(True)
                    | (ScheduleBlock.source != "scheduler")
                    | (ScheduleBlock.status != "planned")
                ),
            )
        )
    ).scalars()
    locked_blocks = [LockedBlock(b.id, b.task_id, b.start_at, b.end_at) for b in protected_rows]

    goal_titles = {g.id: g.title for g in (await db.execute(select(Goal).where(Goal.user_id == user_id))).scalars()}
    task_rows = (await db.execute(select(Task).where(Task.user_id == user_id))).scalars().all()
    completed_ids = frozenset(t.id for t in task_rows if t.status == "completed")
    candidates = [
        TaskCandidate(
            id=t.id,
            title=t.title,
            goal_id=t.goal_id,
            goal_title=goal_titles.get(t.goal_id) if t.goal_id else None,
            priority=t.priority,
            remaining_minutes=t.remaining_minutes,
            deadline=t.deadline,
            preferred_time=t.preferred_time,
            energy=t.energy,
        )
        for t in task_rows
        if t.status in {"todo", "in_progress", "paused"} and t.remaining_minutes > 0
    ]

    dep_rows = (
        await db.execute(
            select(TaskDependency).where(
                TaskDependency.user_id == user_id,
                TaskDependency.dependency_type == "blocks",
            )
        )
    ).scalars()
    deps_map: dict[UUID, set[UUID]] = {}
    for d in dep_rows:
        deps_map.setdefault(d.task_id, set()).add(d.depends_on_task_id)

    p_enabled, p_window, p_conf = await personalization_service.get_scheduler_bias(db, user_id)

    return PlanningContext(
        user_id=user_id,
        timezone=zone,
        window_start=window_start,
        window_end=window_end,
        now=current,
        free_windows=free,
        fixed_occurrences=[o for o in fixed if o.start_at < window_end and o.end_at > window_start],
        locked_blocks=locked_blocks,
        tasks=candidates,
        dependencies={k: frozenset(v) for k, v in deps_map.items()},
        completed_task_ids=completed_ids,
        preferences=prefs,
        personalization_enabled=p_enabled,
        personalization_window=p_window,
        personalization_confidence=p_conf,
    )


async def generate_schedule(
    db: AsyncSession,
    user_id: UUID,
    *,
    start: datetime | None = None,
    end: datetime | None = None,
    reason: str = "manual",
    idempotency_key: str | None = None,
) -> ScheduleGenerateOut:
    if idempotency_key is not None:
        existing = (
            await db.execute(
                select(ScheduleRun).where(
                    ScheduleRun.user_id == user_id, ScheduleRun.idempotency_key == idempotency_key
                )
            )
        ).scalar_one_or_none()
        if existing is not None:
            prof = await profile_service.get_profile(db, user_id)
            return run_to_generate_out(existing, prof.planning_version)

    profile = await lock_profile(db, user_id)
    tz = ZoneInfo(profile.timezone)
    now = datetime.now(UTC)
    if start is None and end is None:
        window_start, window_end = default_window(tz, now)
    elif start is not None and end is not None:
        window_start, window_end = start, end
    else:
        raise AppError(422, "VALIDATION_ERROR", "Request validation failed.", {"start": "Provide both start and end."})
    _validate_window(window_start, window_end)

    ctx = await build_context(db, user_id, window_start, window_end, tz=tz, now=now)
    sched_t0 = pytime.perf_counter()
    out = allocator.schedule(ctx)
    validator.validate_output(ctx, out)
    app_metrics.record_scheduler((pytime.perf_counter() - sched_t0) * 1000)

    removed_result = await db.execute(
        delete(ScheduleBlock).where(
            ScheduleBlock.user_id == user_id,
            ScheduleBlock.source == "scheduler",
            ScheduleBlock.status == "planned",
            ScheduleBlock.is_locked.is_(False),
            ScheduleBlock.start_at >= window_start,
            ScheduleBlock.start_at < window_end,
        )
    )
    blocks_removed = int(getattr(removed_result, "rowcount", 0) or 0)

    warning_dicts: list[dict[str, Any]] = [{"code": w.code, "message": w.message} for w in out.warnings]
    run = ScheduleRun(
        user_id=user_id,
        status="completed",
        reason=reason,
        window_start=window_start,
        window_end=window_end,
        input_hash=context_hash(ctx),
        blocks_created=len(out.placements),
        blocks_updated=0,
        blocks_removed=blocks_removed,
        unscheduled_minutes=out.unscheduled_minutes,
        warnings=warning_dicts,
        idempotency_key=idempotency_key,
    )
    db.add(run)
    await db.flush()

    blocks = [
        ScheduleBlock(
            user_id=user_id,
            schedule_run_id=run.id,
            task_id=p.task_id,
            title=p.title,
            kind="session",
            status="planned",
            source="scheduler",
            start_at=p.start_at,
            end_at=p.end_at,
            is_locked=False,
            explain_reason=p.explain_reason,
        )
        for p in out.placements
    ]
    db.add_all(blocks)
    await db.flush()

    changes = [
        ScheduleChange(
            user_id=user_id,
            schedule_run_id=run.id,
            block_id=block.id,
            task_id=block.task_id,
            action="created",
            after_start_at=block.start_at,
            after_end_at=block.end_at,
            reason=block.explain_reason or "Scheduled session.",
        )
        for block in blocks
    ]
    if changes:
        db.add_all(changes)
        await db.flush()

    profile.planning_version += 1
    await db.flush()
    return run_to_generate_out(run, profile.planning_version)


def run_to_generate_out(run: ScheduleRun, planning_version: int = 1) -> ScheduleGenerateOut:
    warnings = [ScheduleWarningOut(code=str(w["code"]), message=str(w["message"])) for w in run.warnings]
    return ScheduleGenerateOut(
        schedule_run_id=run.id,
        status=run.status,
        blocks_created=run.blocks_created,
        blocks_updated=run.blocks_updated,
        blocks_removed=run.blocks_removed,
        planning_version=planning_version,
        summary=ScheduleSummaryOut(
            blocks_created=run.blocks_created,
            blocks_updated=run.blocks_updated,
            blocks_removed=run.blocks_removed,
            unscheduled_minutes=run.unscheduled_minutes,
        ),
        warnings=warnings,
        planning_window=ScheduleWindowOut(start=run.window_start, end=run.window_end),
    )


async def get_schedule(
    db: AsyncSession, user_id: UUID, start: datetime, end: datetime, *, updated_since: datetime | None = None
) -> ScheduleOut:
    _validate_window(start, end)
    stmt = select(ScheduleBlock).where(
        ScheduleBlock.user_id == user_id,
        ScheduleBlock.start_at < end,
        ScheduleBlock.end_at > start,
        ScheduleBlock.status != "cancelled",
    )
    if updated_since is not None:
        stmt = stmt.where(ScheduleBlock.updated_at >= updated_since)
    rows = (await db.execute(stmt.order_by(ScheduleBlock.start_at, ScheduleBlock.id))).scalars()
    fixed = await calendar_service.occurrences(db, user_id, start, end, fixed_only=True)
    profile = await profile_service.get_profile(db, user_id)
    latest = (
        await db.execute(
            select(ScheduleRun).where(ScheduleRun.user_id == user_id).order_by(ScheduleRun.created_at.desc()).limit(1)
        )
    ).scalar_one_or_none()
    return ScheduleOut(
        items=[ScheduleBlockOut.model_validate(b) for b in rows],
        fixed_occurrences=[
            FixedOccurrenceOut(
                event_id=o.event_id,
                title=o.title,
                start_at=o.start_at,
                end_at=o.end_at,
                source=o.source,
                recurring=o.recurring,
            )
            for o in fixed
        ],
        planning_window=ScheduleWindowOut(start=start, end=end),
        latest_run=ScheduleRunOut.model_validate(latest) if latest else None,
        planning_version=profile.planning_version,
        synced_at=datetime.now(UTC),
    )


async def get_today_schedule(db: AsyncSession, user_id: UUID, *, updated_since: datetime | None = None) -> ScheduleOut:
    profile = await profile_service.get_profile(db, user_id)
    tz = ZoneInfo(profile.timezone)
    local_now = datetime.now(UTC).astimezone(tz)
    today_start = datetime(local_now.year, local_now.month, local_now.day, tzinfo=tz).astimezone(UTC)
    return await get_schedule(
        db,
        user_id,
        today_start,
        today_start + timedelta(days=2),
        updated_since=updated_since,
    )


async def get_run(db: AsyncSession, user_id: UUID, run_id: UUID) -> ScheduleRun:
    return await get_owned(db, ScheduleRun, run_id, user_id, RUN_NOT_FOUND)


async def set_block_locked(
    db: AsyncSession,
    user_id: UUID,
    block_id: UUID,
    *,
    locked: bool,
    version: int | None = None,
    expected_planning_version: int | None = None,
) -> ScheduleBlock:
    profile = await lock_profile(db, user_id)
    block = await get_owned(db, ScheduleBlock, block_id, user_id, BLOCK_NOT_FOUND)
    if version is not None and version != block.version:
        raise AppError(409, "VERSION_CONFLICT", "This schedule block changed elsewhere. Refresh and try again.")
    if expected_planning_version is not None and expected_planning_version != profile.planning_version:
        raise AppError(409, "VERSION_CONFLICT", "Your schedule changed elsewhere. Refresh and try again.")
    block.is_locked = locked
    block.version += 1
    profile.planning_version += 1
    await db.flush()
    return block
