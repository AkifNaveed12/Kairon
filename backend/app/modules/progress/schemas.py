from datetime import datetime
from typing import Any
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field


class ProgressRecordOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    task_id: UUID | None
    goal_id: UUID | None
    schedule_block_id: UUID | None
    focus_session_id: UUID | None
    planned_minutes: int
    actual_minutes: int
    remaining_minutes: int
    status: str
    recorded_at: datetime
    created_at: datetime


class ProgressSummaryOut(BaseModel):
    planned_minutes: int
    actual_minutes: int
    completion_rate: float
    tasks_completed: int
    tasks_missed: int


class ActivityRecordOut(BaseModel):
    model_config = ConfigDict(from_attributes=True, populate_by_name=True)

    id: UUID
    task_id: UUID | None
    goal_id: UUID | None
    activity_type: str
    metadata: dict[str, Any] = Field(validation_alias="metadata_")
    created_at: datetime
