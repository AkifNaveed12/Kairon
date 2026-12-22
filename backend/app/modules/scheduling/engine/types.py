"""Pure data structures for the deterministic Scheduler V1 engine."""

import hashlib
import json
from dataclasses import dataclass, field
from datetime import datetime
from uuid import UUID
from zoneinfo import ZoneInfo

from app.modules.availability.domain import Interval
from app.modules.calendar.domain import Occurrence
from app.modules.profile.preferences import PlanningPreferences


@dataclass(frozen=True)
class TaskCandidate:
    id: UUID
    title: str
    goal_id: UUID | None
    goal_title: str | None
    priority: str  # low | normal | high
    remaining_minutes: int
    deadline: datetime | None = None
    preferred_time: str | None = None  # morning | afternoon | evening | any
    energy: str | None = None  # low | medium | high


@dataclass(frozen=True)
class LockedBlock:
    id: UUID
    task_id: UUID | None
    start_at: datetime
    end_at: datetime


@dataclass(frozen=True)
class WeeklyQuota:
    """Minutes of a goal's weekly commitment still to plan inside [start, end) (the window's part of one week)."""

    goal_id: UUID
    start: datetime
    end: datetime
    minutes: int


@dataclass(frozen=True)
class PlanningContext:
    user_id: UUID
    timezone: ZoneInfo
    window_start: datetime
    window_end: datetime
    now: datetime
    free_windows: list[Interval]
    fixed_occurrences: list[Occurrence]
    locked_blocks: list[LockedBlock]
    tasks: list[TaskCandidate]
    dependencies: dict[UUID, frozenset[UUID]] = field(default_factory=dict)
    completed_task_ids: frozenset[UUID] = field(default_factory=frozenset)
    preferences: PlanningPreferences = field(default_factory=PlanningPreferences)
    personalization_enabled: bool = False
    personalization_window: str | None = None
    personalization_confidence: str | None = None
    weekly_quotas: list[WeeklyQuota] = field(default_factory=list)
    # Short windows right after bedtime (max_sleep_delay_minutes); used only when a weekly quota can't fit otherwise.
    overflow_windows: list[Interval] = field(default_factory=list)


@dataclass(frozen=True)
class PlannedPlacement:
    task_id: UUID
    title: str
    start_at: datetime
    end_at: datetime
    explain_reason: str


@dataclass(frozen=True)
class ScheduleWarning:
    code: str
    message: str


@dataclass(frozen=True)
class ScheduleOutput:
    placements: list[PlannedPlacement]
    unscheduled_minutes: int
    warnings: list[ScheduleWarning]


def context_hash(ctx: PlanningContext) -> str:
    """Deterministic SHA-256 hash of scheduler inputs for `schedule_runs.input_hash`."""
    payload = {
        "tz": ctx.timezone.key,
        "window": [ctx.window_start.isoformat(), ctx.window_end.isoformat()],
        "prefs": ctx.preferences.to_dict(),
        "personalization": (
            [ctx.personalization_window, ctx.personalization_confidence] if ctx.personalization_enabled else None
        ),
        "free": [[s.isoformat(), e.isoformat()] for s, e in ctx.free_windows],
        "locked": [[str(b.id), b.start_at.isoformat(), b.end_at.isoformat()] for b in ctx.locked_blocks],
        "quotas": [[str(q.goal_id), q.start.isoformat(), q.end.isoformat(), q.minutes] for q in ctx.weekly_quotas],
        "overflow": [[s.isoformat(), e.isoformat()] for s, e in ctx.overflow_windows],
        "tasks": [
            [
                str(t.id),
                t.priority,
                t.remaining_minutes,
                t.deadline.isoformat() if t.deadline else None,
                t.preferred_time,
                sorted(str(d) for d in ctx.dependencies.get(t.id, ())),
            ]
            for t in sorted(ctx.tasks, key=lambda x: str(x.id))
        ],
    }
    raw = json.dumps(payload, separators=(",", ":"), sort_keys=True).encode("utf-8")
    return hashlib.sha256(raw).hexdigest()
