from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

from app.modules.progress.schemas import ProgressRecordOut
from app.modules.scheduling.schemas import GenerateReason, ScheduleBlockOut, ScheduleRunOut
from app.modules.tasks.schemas import TaskOut


class RescheduleIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    start: datetime | None = None
    end: datetime | None = None
    task_id: UUID | None = None
    reason: GenerateReason = "manual"
    expected_planning_version: int | None = Field(default=None, ge=1)


class ScheduleBlockUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    start_at: datetime | None = None
    end_at: datetime | None = None
    is_locked: bool | None = None
    version: int | None = Field(default=None, ge=1)
    expected_planning_version: int | None = Field(default=None, ge=1)


class BlockCompleteIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    actual_minutes: int | None = Field(default=None, ge=1, le=600)
    mark_task_completed: bool = False
    version: int | None = Field(default=None, ge=1)
    expected_planning_version: int | None = Field(default=None, ge=1)


class BlockMissIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    reason: str | None = Field(default=None, max_length=250)
    reschedule: bool = True
    version: int | None = Field(default=None, ge=1)
    expected_planning_version: int | None = Field(default=None, ge=1)


class BlockPartialIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    actual_minutes: int = Field(ge=1, le=600)
    version: int | None = Field(default=None, ge=1)
    expected_planning_version: int | None = Field(default=None, ge=1)


class ReschedulingSummaryOut(BaseModel):
    triggered: bool
    status: str
    schedule_run_id: UUID | None = None
    changes_count: int = 0


class BlockCompleteOut(BaseModel):
    block: ScheduleBlockOut
    progress: ProgressRecordOut
    task: TaskOut | None = None
    schedule_updated: bool
    schedule_run_id: UUID | None = None
    planning_version: int


class BlockMissOut(BaseModel):
    block: ScheduleBlockOut
    progress: ProgressRecordOut
    rescheduling: ReschedulingSummaryOut
    planning_version: int


class BlockPartialOut(BaseModel):
    block: ScheduleBlockOut
    task: TaskOut | None = None
    progress: ProgressRecordOut
    rescheduling: ReschedulingSummaryOut
    planning_version: int


class ScheduleChangeOut(BaseModel):
    id: UUID
    schedule_run_id: UUID
    block_id: UUID | None
    task_id: UUID | None
    task_title: str | None = None
    action: str
    before_start_at: datetime | None
    before_end_at: datetime | None
    after_start_at: datetime | None
    after_end_at: datetime | None
    reason: str
    created_at: datetime


class ScheduleChangesOut(BaseModel):
    items: list[ScheduleChangeOut]
    latest_run: ScheduleRunOut | None
    planning_version: int


class CatchUpOut(BaseModel):
    """Result of folding never-done past sessions back into the plan."""

    missed_count: int
    rescheduling: ReschedulingSummaryOut | None = None
    planning_version: int
