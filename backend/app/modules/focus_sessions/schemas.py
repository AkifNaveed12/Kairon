from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

from app.modules.progress.schemas import ProgressRecordOut
from app.modules.tasks.schemas import TaskOut


class FocusStart(BaseModel):
    model_config = ConfigDict(extra="forbid")

    task_id: UUID
    planned_minutes: int | None = Field(default=None, ge=1, le=600)
    schedule_block_id: UUID | None = None
    note: str | None = Field(default=None, max_length=5000)


class FocusFinish(BaseModel):
    model_config = ConfigDict(extra="forbid")

    actual_minutes: int | None = Field(default=None, ge=0, le=1440)
    note: str | None = Field(default=None, max_length=5000)
    mark_task_completed: bool = False


class FocusNoteUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    note: str | None = Field(default=None, max_length=5000)
    version: int | None = Field(default=None, ge=1)


class FocusSessionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    task_id: UUID | None
    schedule_block_id: UUID | None
    status: str
    started_at: datetime
    paused_at: datetime | None
    paused_total_seconds: int
    finished_at: datetime | None
    planned_minutes: int
    actual_minutes: int | None
    note: str | None
    version: int
    created_at: datetime
    updated_at: datetime


class FocusFinishOut(BaseModel):
    session: FocusSessionOut
    task: TaskOut | None
    progress: ProgressRecordOut
