from datetime import date, timedelta
from typing import Any
from uuid import UUID
from zoneinfo import ZoneInfo

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.modules.availability.domain import Rule, free_windows
from app.modules.availability.models import AvailabilityRule
from app.modules.availability.schemas import FreeWindow, RuleCreate, RuleUpdate
from app.modules.calendar import service as calendar_service
from app.modules.profile import service as profile_service
from app.shared.ownership import apply_changes, get_owned
from app.shared.pagination import PageParams, paginate
from app.shared.time import local_day_bounds

NOT_FOUND = "AVAILABILITY_RULE_NOT_FOUND"
MAX_FREE_DAYS = 31


def _validate(rule: AvailabilityRule) -> None:
    fields = {}
    if rule.start_time == rule.end_time:
        fields["end_time"] = "Start and end can't be the same time."
    if rule.valid_from and rule.valid_until and rule.valid_from > rule.valid_until:
        fields["valid_until"] = "Must be on or after valid_from."
    if fields:
        raise AppError(422, "VALIDATION_ERROR", "Request validation failed.", fields)


async def list_rules(db: AsyncSession, user_id: UUID, params: PageParams) -> dict[str, Any]:
    query = select(AvailabilityRule).where(AvailabilityRule.user_id == user_id)
    return await paginate(
        db, query.order_by(AvailabilityRule.weekday, AvailabilityRule.start_time, AvailabilityRule.id), params
    )


async def create_rule(db: AsyncSession, user_id: UUID, body: RuleCreate) -> AvailabilityRule:
    rule = AvailabilityRule(user_id=user_id, **body.model_dump())
    _validate(rule)
    db.add(rule)
    await db.flush()
    from app.modules.rescheduling import service as rescheduling_service

    await rescheduling_service.trigger_for_mutation(
        db, user_id, reason="availability_changed", trigger_label="availability change"
    )
    return rule


async def update_rule(db: AsyncSession, user_id: UUID, rule_id: UUID, body: RuleUpdate) -> AvailabilityRule:
    rule = await get_owned(db, AvailabilityRule, rule_id, user_id, NOT_FOUND)
    changes = body.model_dump(exclude_unset=True)
    for key in ("weekday", "start_time", "end_time", "kind", "is_active"):
        if key in changes and changes[key] is None:
            raise AppError(422, "VALIDATION_ERROR", "Request validation failed.", {key: "Cannot be null."})
    apply_changes(rule, changes)
    _validate(rule)
    await db.flush()
    from app.modules.rescheduling import service as rescheduling_service

    await rescheduling_service.trigger_for_mutation(
        db, user_id, reason="availability_changed", trigger_label="availability change"
    )
    return rule


async def delete_rule(db: AsyncSession, user_id: UUID, rule_id: UUID) -> None:
    await db.delete(await get_owned(db, AvailabilityRule, rule_id, user_id, NOT_FOUND))
    await db.flush()
    from app.modules.rescheduling import service as rescheduling_service

    await rescheduling_service.trigger_for_mutation(
        db, user_id, reason="availability_changed", trigger_label="availability change"
    )


async def free_time(db: AsyncSession, user_id: UUID, first: date, last: date) -> list[FreeWindow]:
    """Free windows for local days first..last in the user's timezone."""
    if last < first or (last - first).days >= MAX_FREE_DAYS:
        raise AppError(422, "INVALID_RANGE", f"Range must be 1–{MAX_FREE_DAYS} days.")
    tz = ZoneInfo((await profile_service.get_profile(db, user_id)).timezone)
    rows = (await db.execute(select(AvailabilityRule).where(AvailabilityRule.user_id == user_id))).scalars()
    rules = [Rule(r.weekday, r.start_time, r.end_time, r.kind, r.valid_from, r.valid_until, r.is_active) for r in rows]
    start, _ = local_day_bounds(first, tz)
    _, end = local_day_bounds(last, tz)
    busy = await calendar_service.occurrences(db, user_id, start - timedelta(days=1), end, fixed_only=True)
    windows = free_windows(rules, [(o.start_at, o.end_at) for o in busy], tz, first, last)
    return [FreeWindow(start_at=s, end_at=e, minutes=int((e - s).total_seconds() // 60)) for s, e in windows]
