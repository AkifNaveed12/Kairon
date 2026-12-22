"""Background job retry policy, pool routing, and failure classification (planning.md §23, §41, HANDOFF B4)."""

from app.core.errors import AppError
from app.modules.integrations.providers.errors import ReauthRequiredError, ResourceGoneError

SCHEDULE_STAGES = ("goals", "schedule", "roadmap", "time", "plan")

JOB_POOLS = ("default", "ai", "imports", "sync", "notifications")

JOB_TYPE_POOL: dict[str, str] = {
    "schedule.generate": "default",
    "schedule.reschedule": "default",
    "analytics.aggregate": "default",
    "timetable.extract": "ai",
    "roadmap.extract": "ai",
    "resources.import": "ai",
    "notion.import": "imports",
    "calendar.sync": "sync",
    "github.sync": "sync",
    "notifications.deliver": "notifications",
}

# A person is watching these jobs on screen. A failure must reach the app at once ("dead" + error) instead of being
# requeued: the model router already tried every model, and a requeued job is never picked up when no worker runs.
INTERACTIVE_JOB_TYPES = frozenset({"roadmap.extract", "resources.import"})

JOB_TYPE_PROVIDER: dict[str, str | None] = {
    "timetable.extract": "gemini",
    "roadmap.extract": "gemini",
    "resources.import": "gemini",
    "notion.import": "notion",
    "calendar.sync": "google_calendar",
    "github.sync": "github",
}


def pool_for_job_type(job_type: str) -> str:
    """Return the worker pool owning `job_type`, falling back to `default`."""
    return JOB_TYPE_POOL.get(job_type, "default")


def provider_for_job_type(job_type: str) -> str | None:
    """Return the external provider semaphore key for `job_type`, if any."""
    return JOB_TYPE_PROVIDER.get(job_type)


def is_permanent_failure(exc: BaseException) -> bool:
    """Classify non-retryable poison-job failures so they move straight to `dead`."""
    if isinstance(exc, (ValueError, KeyError, ReauthRequiredError, ResourceGoneError)):
        return True
    if isinstance(exc, AppError):
        return 400 <= exc.status < 500 and exc.status != 429
    return False


def backoff_seconds(attempts: int) -> int:
    """Exponential retry backoff capped at 15 minutes."""
    return int(min(900, 15 * (2 ** max(0, attempts - 1))))
