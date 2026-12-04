"""Effort & progress math (planning.md §22, database_schema.md §17)."""


def apply_work_to_effort(
    original_estimate: int,
    current_remaining: int,
    current_actual: int,
    worked_minutes: int,
    *,
    mark_completed: bool = False,
) -> tuple[int, int, str]:
    """Return `(remaining_minutes, actual_minutes, progress_status)` without touching `original_estimate`."""
    del original_estimate  # immutable baseline kept on the task
    worked = max(0, worked_minutes)
    new_actual = current_actual + worked
    new_remaining = 0 if mark_completed else max(0, current_remaining - worked)
    status = "completed" if (mark_completed or new_remaining == 0) else "partial"
    return new_remaining, new_actual, status


def completion_rate(planned_minutes: int, actual_minutes: int) -> float:
    """Ratio of actual to planned effort, rounded to 4 decimals."""
    if planned_minutes <= 0:
        return 1.0 if actual_minutes > 0 else 0.0
    return round(actual_minutes / planned_minutes, 4)
