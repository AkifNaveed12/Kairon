"""Background job retry policy and stage definitions (planning.md §23, HANDOFF B4)."""

SCHEDULE_STAGES = ("goals", "schedule", "roadmap", "time", "plan")


def backoff_seconds(attempts: int) -> int:
    """Exponential retry backoff capped at 15 minutes."""
    return int(min(900, 15 * (2 ** max(0, attempts - 1))))
