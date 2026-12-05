from datetime import UTC, date, datetime, time, timedelta
from uuid import UUID
from zoneinfo import ZoneInfo

from sqlalchemy import case, func, select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.cache import app_cache
from app.core.errors import AppError
from app.modules.analytics.domain import (
    MAX_ANALYTICS_DAYS,
    BlockFact,
    ProgressFact,
    build_daily_buckets,
    safe_rate,
    trend_delta_percent,
)
from app.modules.analytics.models import DailyAnalyticsSnapshot
from app.modules.analytics.schemas import (
    AnalyticsOverviewOut,
    AnalyticsRefreshOut,
    DailyMetricOut,
    DashboardNotificationOut,
    DashboardOut,
    DashboardScheduleItemOut,
    DashboardTaskOut,
    GoalProgressMetricOut,
)
from app.modules.availability.domain import free_windows
from app.modules.calendar import service as calendar_service
from app.modules.goals.models import Goal
from app.modules.jobs import service as jobs_service
from app.modules.notifications.models import Notification
from app.modules.profile import service as profile_service
from app.modules.profile.preferences import PlanningPreferences
from app.modules.progress.models import ProgressRecord
from app.modules.scheduling import service as scheduling_service
from app.modules.scheduling.models import ScheduleBlock, ScheduleChange
from app.modules.tasks.models import Task
from app.modules.weekly_targets import service as weekly_targets_service
from app.shared.pagination import PageParams
from app.shared.time import local_date, local_datetime

JOB_TYPE = "analytics.aggregate"


async def aggregate_snapshots(
    db: AsyncSession,
    user_id: UUID,
    *,
    start_date: date | None = None,
    end_date: date | None = None,
    now: datetime | None = None,
) -> int:
    """Compute and upsert pre-aggregated daily metrics in bounded queries (no N+1)."""
    profile = await profile_service.get_profile(db, user_id)
    tz = ZoneInfo(profile.timezone)
    prefs = PlanningPreferences.from_raw(profile.preferences)
    current = now or datetime.now(UTC)
    today = local_date(current, tz)
    e_date = end_date or today
    s_date = start_date or (e_date - timedelta(days=29))
    if e_date < s_date or (e_date - s_date).days + 1 > MAX_ANALYTICS_DAYS:
        raise AppError(422, "INVALID_RANGE", f"Analytics range must be 1 to {MAX_ANALYTICS_DAYS} days.")

    w_start = local_datetime(s_date, time.min, tz)
    w_end = local_datetime(e_date + timedelta(days=1), time.min, tz)

    block_rows = (
        await db.execute(
            select(ScheduleBlock.start_at, ScheduleBlock.end_at, ScheduleBlock.status).where(
                ScheduleBlock.user_id == user_id,
                ScheduleBlock.start_at >= w_start,
                ScheduleBlock.start_at < w_end,
            )
        )
    ).all()
    progress_rows = (
        await db.execute(
            select(ProgressRecord.recorded_at, ProgressRecord.actual_minutes, ProgressRecord.status).where(
                ProgressRecord.user_id == user_id,
                ProgressRecord.recorded_at >= w_start,
                ProgressRecord.recorded_at < w_end,
            )
        )
    ).all()
    change_rows = (
        await db.execute(
            select(ScheduleChange.created_at).where(
                ScheduleChange.user_id == user_id,
                ScheduleChange.action.in_(("moved", "resized", "removed")),
                ScheduleChange.created_at >= w_start,
                ScheduleChange.created_at < w_end,
            )
        )
    ).scalars()

    rules = await scheduling_service.effective_rules(db, user_id, prefs)
    fixed = await calendar_service.occurrences(
        db, user_id, w_start - timedelta(days=1), w_end + timedelta(days=1), fixed_only=True
    )
    free = free_windows(rules, [(o.start_at, o.end_at) for o in fixed], tz, s_date, e_date)
    available_by_day: dict[date, int] = {}
    for iv_start, iv_end in free:
        cur = iv_start
        while cur < iv_end:
            d = local_date(cur, tz)
            next_midnight = local_datetime(d + timedelta(days=1), time.min, tz)
            chunk_end = min(iv_end, next_midnight)
            available_by_day[d] = available_by_day.get(d, 0) + max(0, int((chunk_end - cur).total_seconds() // 60))
            cur = chunk_end

    buckets = build_daily_buckets(
        s_date,
        e_date,
        tz,
        blocks=[BlockFact(r.start_at, r.end_at, r.status) for r in block_rows],
        progress=[ProgressFact(r.recorded_at, r.actual_minutes, r.status) for r in progress_rows],
        rescheduled_at=list(change_rows),
        available_by_day=available_by_day,
    )
    rows_payload = [
        {
            "user_id": user_id,
            "metric_date": b.metric_date,
            "timezone": tz.key,
            "planned_minutes": b.planned_minutes,
            "actual_minutes": b.actual_minutes,
            "available_minutes": b.available_minutes,
            "completed_sessions": b.completed_sessions,
            "missed_sessions": b.missed_sessions,
            "rescheduled_sessions": b.rescheduled_sessions,
            "computed_at": current,
        }
        for b in buckets
    ]
    if rows_payload:
        stmt = pg_insert(DailyAnalyticsSnapshot).values(rows_payload)
        stmt = stmt.on_conflict_do_update(
            index_elements=["user_id", "metric_date"],
            set_={
                "timezone": stmt.excluded.timezone,
                "planned_minutes": stmt.excluded.planned_minutes,
                "actual_minutes": stmt.excluded.actual_minutes,
                "available_minutes": stmt.excluded.available_minutes,
                "completed_sessions": stmt.excluded.completed_sessions,
                "missed_sessions": stmt.excluded.missed_sessions,
                "rescheduled_sessions": stmt.excluded.rescheduled_sessions,
                "computed_at": stmt.excluded.computed_at,
            },
        )
        await db.execute(stmt)
        await db.flush()
    app_cache.invalidate_user(user_id, "analytics_overview")
    return len(rows_payload)


async def enqueue_refresh(db: AsyncSession, user_id: UUID) -> AnalyticsRefreshOut:
    hour_key = datetime.now(UTC).strftime("%Y-%m-%d-%H")
    job = await jobs_service.enqueue(db, user_id, JOB_TYPE, {}, idempotency_key=f"analytics:{hour_key}")
    return AnalyticsRefreshOut(status="queued", days_updated=0, job_id=job.id)


async def _goal_metrics(db: AsyncSession, user_id: UUID) -> list[GoalProgressMetricOut]:
    rows = (
        await db.execute(
            select(
                Goal.id,
                Goal.title,
                Goal.status,
                func.count(Task.id).label("total_tasks"),
                func.coalesce(func.sum(case((Task.status == "completed", 1), else_=0)), 0).label("completed_tasks"),
            )
            .outerjoin(Task, (Task.goal_id == Goal.id) & (Task.user_id == user_id) & (Task.status != "archived"))
            .where(Goal.user_id == user_id, Goal.status.in_(("active", "completed")))
            .group_by(Goal.id, Goal.title, Goal.status)
            .order_by(Goal.status, Goal.created_at)
            .limit(25)
        )
    ).all()
    return [
        GoalProgressMetricOut(
            goal_id=r.id,
            title=r.title,
            status=r.status,
            completed_tasks=int(r.completed_tasks or 0),
            total_tasks=int(r.total_tasks or 0),
            completion_rate=safe_rate(int(r.completed_tasks or 0), int(r.total_tasks or 0)),
        )
        for r in rows
    ]


async def get_overview(
    db: AsyncSession,
    user_id: UUID,
    *,
    days: int = 7,
    target_date: date | None = None,
    now: datetime | None = None,
) -> AnalyticsOverviewOut:
    if days < 1 or days > MAX_ANALYTICS_DAYS:
        raise AppError(422, "INVALID_RANGE", f"Days must be between 1 and {MAX_ANALYTICS_DAYS}.")
    profile = await profile_service.get_profile(db, user_id)
    tz = ZoneInfo(profile.timezone)
    current = now or datetime.now(UTC)
    end_date = target_date or local_date(current, tz)
    start_date = end_date - timedelta(days=days - 1)
    cache_key = f"{days}:{end_date.isoformat()}:{tz.key}"
    cached = app_cache.get(user_id, "analytics_overview", cache_key)
    if isinstance(cached, AnalyticsOverviewOut) and target_date is None and now is None:
        return cached

    existing = (
        (
            await db.execute(
                select(DailyAnalyticsSnapshot)
                .where(
                    DailyAnalyticsSnapshot.user_id == user_id,
                    DailyAnalyticsSnapshot.metric_date >= start_date,
                    DailyAnalyticsSnapshot.metric_date <= end_date,
                )
                .order_by(DailyAnalyticsSnapshot.metric_date.asc())
            )
        )
        .scalars()
        .all()
    )
    latest_computed = max((r.computed_at for r in existing), default=None)
    if len(existing) < days or latest_computed is None or (current - latest_computed) > timedelta(minutes=5):
        await aggregate_snapshots(db, user_id, start_date=start_date, end_date=end_date, now=current)
        existing = (
            (
                await db.execute(
                    select(DailyAnalyticsSnapshot)
                    .where(
                        DailyAnalyticsSnapshot.user_id == user_id,
                        DailyAnalyticsSnapshot.metric_date >= start_date,
                        DailyAnalyticsSnapshot.metric_date <= end_date,
                    )
                    .order_by(DailyAnalyticsSnapshot.metric_date.asc())
                )
            )
            .scalars()
            .all()
        )

    prev_start = start_date - timedelta(days=days)
    prev_end = start_date - timedelta(days=1)
    prev_actual = (
        await db.execute(
            select(func.coalesce(func.sum(DailyAnalyticsSnapshot.actual_minutes), 0)).where(
                DailyAnalyticsSnapshot.user_id == user_id,
                DailyAnalyticsSnapshot.metric_date >= prev_start,
                DailyAnalyticsSnapshot.metric_date <= prev_end,
            )
        )
    ).scalar_one()

    planned_mins = sum(r.planned_minutes for r in existing)
    actual_mins = sum(r.actual_minutes for r in existing)
    avail_mins = sum(r.available_minutes for r in existing)
    done_sess = sum(r.completed_sessions for r in existing)
    miss_sess = sum(r.missed_sessions for r in existing)
    resch_sess = sum(r.rescheduled_sessions for r in existing)

    overview = AnalyticsOverviewOut(
        start_date=start_date,
        end_date=end_date,
        timezone=tz.key,
        planned_minutes=planned_mins,
        actual_minutes=actual_mins,
        available_minutes=avail_mins,
        completion_rate=safe_rate(actual_mins, planned_mins),
        schedule_adherence=safe_rate(done_sess, done_sess + miss_sess),
        utilization_rate=safe_rate(actual_mins, avail_mins),
        completed_sessions=done_sess,
        missed_sessions=miss_sess,
        rescheduled_sessions=resch_sess,
        actual_minutes_trend_percent=trend_delta_percent(actual_mins, int(prev_actual or 0)),
        daily=[DailyMetricOut.model_validate(r) for r in existing],
        goals=await _goal_metrics(db, user_id),
    )
    if target_date is None and now is None:
        app_cache.set(user_id, "analytics_overview", cache_key, overview)
    return overview


async def get_dashboard(
    db: AsyncSession,
    user_id: UUID,
    *,
    target_date: date | None = None,
    now: datetime | None = None,
) -> DashboardOut:
    """Single bounded dashboard projection (`API_SPECIFICATION §115`, no N+1)."""
    profile = await profile_service.get_profile(db, user_id)
    tz = ZoneInfo(profile.timezone)
    current = now or datetime.now(UTC)
    day = target_date or local_date(current, tz)
    day_start = local_datetime(day, time.min, tz)
    day_end = local_datetime(day + timedelta(days=1), time.min, tz)

    blocks = (
        await db.execute(
            select(ScheduleBlock)
            .where(
                ScheduleBlock.user_id == user_id,
                ScheduleBlock.start_at >= day_start,
                ScheduleBlock.start_at < day_end,
                ScheduleBlock.status != "cancelled",
            )
            .order_by(ScheduleBlock.start_at.asc())
            .limit(40)
        )
    ).scalars()
    next_tasks = (
        await db.execute(
            select(Task)
            .where(Task.user_id == user_id, Task.status.in_(("todo", "in_progress", "paused")))
            .order_by(Task.deadline.asc().nulls_last(), Task.created_at.asc())
            .limit(10)
        )
    ).scalars()
    notices = (
        await db.execute(
            select(Notification)
            .where(
                Notification.user_id == user_id,
                Notification.dismissed_at.is_(None),
                Notification.visible_at <= current,
                Notification.expires_at > current,
            )
            .order_by(Notification.visible_at.desc())
            .limit(10)
        )
    ).scalars()
    targets_res = await weekly_targets_service.list_targets(
        db, user_id, PageParams(page=1, limit=20), week_start=day, goal_id=None
    )
    overview = await get_overview(db, user_id, days=7, target_date=day, now=current)

    return DashboardOut(
        date=day,
        timezone=tz.key,
        schedule=[
            DashboardScheduleItemOut(
                id=b.id,
                task_id=b.task_id,
                title=b.title,
                start_at=b.start_at,
                end_at=b.end_at,
                status=b.status,
                is_locked=b.is_locked,
            )
            for b in blocks
        ],
        next_tasks=[
            DashboardTaskOut(
                id=t.id,
                title=t.title,
                priority=t.priority,
                status=t.status,
                remaining_minutes=t.remaining_minutes,
                deadline=t.deadline,
            )
            for t in next_tasks
        ],
        active_goals=[g for g in overview.goals if g.status == "active"],
        weekly_targets=[t.model_dump(mode="json") for t in targets_res.get("items", [])],
        progress=overview,
        notifications=[
            DashboardNotificationOut(
                id=n.id,
                category=n.category,
                title=n.title,
                deep_link=n.deep_link,
                read=n.read_at is not None,
                created_at=n.created_at,
            )
            for n in notices
        ],
    )
