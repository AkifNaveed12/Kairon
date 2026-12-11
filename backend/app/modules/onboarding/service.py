from typing import Any
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.modules.goals.models import Goal
from app.modules.jobs import service as jobs_service
from app.modules.jobs.models import Job
from app.modules.onboarding.schemas import OnboardingCompleteIn, OnboardingCompleteOut
from app.modules.profile import service as profile_service
from app.modules.profile.schemas import ProfileUpdate
from app.modules.roadmaps.models import Roadmap, RoadmapItem
from app.modules.tasks.models import Task


async def complete_onboarding(
    db: AsyncSession,
    user_id: UUID,
    body: OnboardingCompleteIn,
    *,
    idempotency_key: str | None = None,
) -> tuple[OnboardingCompleteOut, bool]:
    """Commit onboarding goals/tasks, set `onboarding_completed`, and enqueue `schedule.generate`."""
    if idempotency_key is not None:
        existing_job = (
            await db.execute(select(Job).where(Job.user_id == user_id, Job.idempotency_key == idempotency_key))
        ).scalar_one_or_none()
        if existing_job is not None:
            return (
                OnboardingCompleteOut(
                    job_id=existing_job.id,
                    status=existing_job.status,
                    onboarding_completed=True,
                ),
                False,
            )

    if body.domains is not None:
        await profile_service.update_profile(
            db, user_id, ProfileUpdate(domains=body.domains, onboarding_completed=True)
        )
    else:
        await profile_service.update_profile(db, user_id, ProfileUpdate(onboarding_completed=True))

    for g in body.goals:
        goal = Goal(
            user_id=user_id,
            title=g.title,
            category=g.category,
            target_date=g.target_date,
            priority=g.priority,
            status="active",
            weekly_target_minutes=g.weekly_target_minutes,
        )
        db.add(goal)
        await db.flush()
        if g.roadmap_description:
            db.add(Roadmap(user_id=user_id, goal_id=goal.id, title=g.title, description=g.roadmap_description))
        for task_title in g.task_titles:
            db.add(
                Task(
                    user_id=user_id,
                    goal_id=goal.id,
                    title=task_title,
                    priority=g.priority,
                    original_estimate_minutes=45,
                    remaining_minutes=45,
                )
            )
    await db.flush()

    await _ensure_starter_tasks(db, user_id)

    payload: dict[str, Any] = {"reason": "onboarding"}
    if body.start is not None and body.end is not None:
        payload["start"] = body.start.isoformat()
        payload["end"] = body.end.isoformat()

    job = await jobs_service.enqueue(
        db,
        user_id,
        "schedule.generate",
        payload,
        stage="goals",
        idempotency_key=idempotency_key,
    )
    return (
        OnboardingCompleteOut(job_id=job.id, status=job.status, onboarding_completed=True),
        job.status == "queued",
    )


async def _ensure_starter_tasks(db: AsyncSession, user_id: UUID) -> None:
    """Create starter 45m tasks for active onboarding goals that have no tasks yet so V1 schedules work right away."""
    goals = (
        (await db.execute(select(Goal).where(Goal.user_id == user_id, Goal.status.in_(("active", "planned")))))
        .scalars()
        .all()
    )
    if not goals:
        return
    existing_goal_ids = set(
        (
            await db.execute(
                select(Task.goal_id).where(
                    Task.user_id == user_id,
                    Task.goal_id.is_not(None),
                    Task.status.in_(("todo", "in_progress", "paused")),
                )
            )
        ).scalars()
    )
    missing_goals = [g for g in goals if g.id not in existing_goal_ids]
    if not missing_goals:
        return
    missing_goal_ids = [g.id for g in missing_goals]
    item_rows = (
        await db.execute(
            select(Roadmap.goal_id, RoadmapItem)
            .join(Roadmap, Roadmap.id == RoadmapItem.roadmap_id)
            .where(
                Roadmap.goal_id.in_(missing_goal_ids),
                RoadmapItem.user_id == user_id,
                RoadmapItem.status.in_(("todo", "in_progress")),
            )
            .order_by(RoadmapItem.position)
        )
    ).all()
    items_by_goal: dict[UUID, list[RoadmapItem]] = {}
    for g_id, r_item in item_rows:
        items_by_goal.setdefault(g_id, []).append(r_item)

    for goal in missing_goals:
        items = items_by_goal.get(goal.id, [])
        if items:
            for item in items[:5]:
                mins = min(10000, max(1, item.estimated_minutes or 45))
                db.add(
                    Task(
                        user_id=user_id,
                        goal_id=goal.id,
                        roadmap_item_id=item.id,
                        title=item.title,
                        priority=goal.priority,
                        original_estimate_minutes=mins,
                        remaining_minutes=mins,
                    )
                )
        else:
            db.add(
                Task(
                    user_id=user_id,
                    goal_id=goal.id,
                    title=f"Focus session: {goal.title}"[:200],
                    priority=goal.priority,
                    original_estimate_minutes=45,
                    remaining_minutes=45,
                )
            )
    await db.flush()
