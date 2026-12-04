"""Hard-constraint validator run before persisting any generated schedule."""

from collections import defaultdict
from datetime import datetime
from uuid import UUID

from app.core.errors import AppError
from app.modules.scheduling.engine.types import PlanningContext, ScheduleOutput


def _overlaps(a_start: datetime, a_end: datetime, b_start: datetime, b_end: datetime) -> bool:
    return a_start < b_end and a_end > b_start


def validate_output(ctx: PlanningContext, out: ScheduleOutput) -> None:
    """Assert every hard scheduling invariant holds before DB write."""
    tasks_by_id = {t.id: t for t in ctx.tasks}
    per_task_minutes: dict[UUID, int] = defaultdict(int)
    task_intervals: dict[UUID, list[tuple[datetime, datetime]]] = defaultdict(list)

    ordered = sorted(out.placements, key=lambda p: p.start_at)
    for i, p in enumerate(ordered):
        if p.end_at <= p.start_at:
            raise AppError(500, "SCHEDULER_VALIDATION_FAILED", "Generated block has non-positive duration.")
        if p.start_at < ctx.window_start or p.end_at > ctx.window_end:
            raise AppError(500, "SCHEDULER_VALIDATION_FAILED", "Generated block falls outside the planning window.")
        if p.task_id not in tasks_by_id:
            raise AppError(500, "SCHEDULER_VALIDATION_FAILED", "Generated block references an unknown task.")

        for occ in ctx.fixed_occurrences:
            if _overlaps(p.start_at, p.end_at, occ.start_at, occ.end_at):
                raise AppError(500, "SCHEDULER_VALIDATION_FAILED", "Generated block overlaps a fixed commitment.")

        for locked in ctx.locked_blocks:
            if _overlaps(p.start_at, p.end_at, locked.start_at, locked.end_at):
                raise AppError(500, "SCHEDULER_VALIDATION_FAILED", "Generated block overlaps a locked block.")

        if i + 1 < len(ordered) and _overlaps(p.start_at, p.end_at, ordered[i + 1].start_at, ordered[i + 1].end_at):
            raise AppError(500, "SCHEDULER_VALIDATION_FAILED", "Generated blocks overlap one another.")

        mins = int((p.end_at - p.start_at).total_seconds() // 60)
        per_task_minutes[p.task_id] += mins
        task_intervals[p.task_id].append((p.start_at, p.end_at))

    for task_id, total in per_task_minutes.items():
        if total > tasks_by_id[task_id].remaining_minutes:
            raise AppError(500, "SCHEDULER_VALIDATION_FAILED", "Scheduled minutes exceed task remaining effort.")

    for task_id, intervals in task_intervals.items():
        first_start = min(s for s, _ in intervals)
        for dep_id in ctx.dependencies.get(task_id, ()):
            if dep_id in ctx.completed_task_ids:
                continue
            dep_intervals = task_intervals.get(dep_id)
            if not dep_intervals:
                raise AppError(500, "SCHEDULER_VALIDATION_FAILED", "Dependent task scheduled before prerequisite.")
            if first_start < max(e for _, e in dep_intervals):
                raise AppError(500, "SCHEDULER_VALIDATION_FAILED", "Dependent task overlaps or precedes prerequisite.")
