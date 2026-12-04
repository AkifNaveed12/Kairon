"""Deterministic scoring and slot-suitability heuristics (no LLM, no randomness)."""

from datetime import UTC, datetime
from uuid import UUID
from zoneinfo import ZoneInfo

from app.modules.scheduling.engine.types import TaskCandidate

_PRIORITY_SCORE = {"high": 300.0, "normal": 150.0, "low": 50.0}
_MAX_DEADLINE = datetime.max.replace(tzinfo=UTC)


def task_score(task: TaskCandidate, now: datetime) -> tuple[float, datetime, UUID]:
    """Deterministic sort key (higher priority/urgency first; ties broken by deadline then UUID)."""
    score = _PRIORITY_SCORE.get(task.priority, 150.0)
    if task.deadline is not None:
        hours_left = (task.deadline - now).total_seconds() / 3600.0
        if hours_left <= 0:
            score += 1000.0  # overdue urgent boost
        elif hours_left <= 24:
            score += 500.0 + (24.0 - hours_left) * 5.0
        elif hours_left <= 72:
            score += 300.0 + (72.0 - hours_left) * 2.0
        elif hours_left <= 168:
            score += 150.0 + (168.0 - hours_left) * 0.5
        else:
            score += max(0.0, 100.0 - hours_left * 0.05)
    # Slight boost for focused tasks so quick wins don't starve behind multi-hour epics of equal rank.
    score += max(0.0, 20.0 - task.remaining_minutes / 60.0)
    return (-score, task.deadline or _MAX_DEADLINE, task.id)


def slot_suitability(task: TaskCandidate, slot_start: datetime, tz: ZoneInfo) -> float:
    """Preference bonus for placing a task into its preferred local time-of-day window."""
    pref = task.preferred_time
    if pref is None or pref == "any":
        return 0.0
    hour = slot_start.astimezone(tz).hour
    if pref == "morning" and 5 <= hour < 12:
        return 50.0
    if pref == "afternoon" and 12 <= hour < 17:
        return 50.0
    if pref == "evening" and 17 <= hour < 23:
        return 50.0
    return 0.0
