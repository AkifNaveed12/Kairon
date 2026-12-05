from datetime import UTC, datetime
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

GenerateReason = Literal[
    "manual",
    "onboarding",
    "task_created",
    "deadline_changed",
    "availability_changed",
    "progress_changed",
    "missed_session",
    "calendar_changed",
    "system",
]


class ScheduleGenerateIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    start: datetime | None = None
    end: datetime | None = None
    reason: GenerateReason = "manual"


class ScheduleWindowOut(BaseModel):
    start: datetime
    end: datetime


class ScheduleWarningOut(BaseModel):
    code: str
    message: str


class ScheduleSummaryOut(BaseModel):
    blocks_created: int
    blocks_updated: int
    blocks_removed: int
    unscheduled_minutes: int


class ScheduleBlockOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    schedule_run_id: UUID | None
    task_id: UUID | None
    calendar_event_id: UUID | None
    title: str
    kind: str
    status: str
    source: str
    start_at: datetime
    end_at: datetime
    is_locked: bool
    explain_reason: str | None
    version: int
    created_at: datetime
    updated_at: datetime


class FixedOccurrenceOut(BaseModel):
    event_id: UUID | None
    title: str
    start_at: datetime
    end_at: datetime
    source: str
    recurring: bool


class ScheduleRunOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    status: str
    reason: str
    window_start: datetime
    window_end: datetime
    input_hash: str | None
    blocks_created: int
    blocks_updated: int
    blocks_removed: int
    unscheduled_minutes: int
    warnings: list[dict[str, Any]]
    version: int
    created_at: datetime
    updated_at: datetime


class ScheduleGenerateOut(BaseModel):
    schedule_run_id: UUID
    status: str
    blocks_created: int
    blocks_updated: int
    blocks_removed: int
    planning_version: int = 1
    summary: ScheduleSummaryOut
    warnings: list[ScheduleWarningOut]
    planning_window: ScheduleWindowOut


class ScheduleOut(BaseModel):
    items: list[ScheduleBlockOut]
    fixed_occurrences: list[FixedOccurrenceOut]
    planning_window: ScheduleWindowOut
    latest_run: ScheduleRunOut | None
    planning_version: int = 1
    synced_at: datetime = Field(default_factory=lambda: datetime.now(UTC))


class BlockVersionIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    version: int | None = Field(default=None, ge=1)
    expected_planning_version: int | None = Field(default=None, ge=1)
