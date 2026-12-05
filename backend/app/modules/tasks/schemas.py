from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

from app.modules.progress.schemas import ProgressRecordOut
from app.shared.validation import Title

Priority = Literal["low", "normal", "high"]
TaskStatus = Literal["todo", "in_progress", "paused", "completed", "skipped", "cancelled", "archived"]
PreferredTime = Literal["morning", "afternoon", "evening", "any"]
Energy = Literal["low", "medium", "high"]
DependencyType = Literal["blocks", "soft"]


class TaskCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Title
    description: str | None = Field(default=None, max_length=5000)
    goal_id: UUID | None = None
    roadmap_item_id: UUID | None = None
    weekly_target_id: UUID | None = None
    priority: Priority = "normal"
    original_estimate_minutes: int = Field(default=45, ge=1, le=10000)
    deadline: datetime | None = None
    preferred_time: PreferredTime | None = None
    energy: Energy | None = None
    is_locked: bool = False
    note: str | None = Field(default=None, max_length=5000)


class TaskUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Title | None = None
    description: str | None = Field(default=None, max_length=5000)
    goal_id: UUID | None = None
    roadmap_item_id: UUID | None = None
    weekly_target_id: UUID | None = None
    priority: Priority | None = None
    status: TaskStatus | None = None
    remaining_minutes: int | None = Field(default=None, ge=0, le=10000)
    deadline: datetime | None = None
    preferred_time: PreferredTime | None = None
    energy: Energy | None = None
    is_locked: bool | None = None
    note: str | None = Field(default=None, max_length=5000)
    version: int | None = Field(default=None, ge=1)


class TaskComplete(BaseModel):
    model_config = ConfigDict(extra="forbid")

    actual_minutes: int = Field(default=0, ge=0, le=1440)
    version: int | None = Field(default=None, ge=1)


class TaskOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    goal_id: UUID | None
    roadmap_item_id: UUID | None
    weekly_target_id: UUID | None
    title: str
    description: str | None
    status: str
    priority: str
    original_estimate_minutes: int
    remaining_minutes: int
    actual_minutes: int
    deadline: datetime | None
    preferred_time: str | None
    energy: str | None
    is_locked: bool
    note: str | None
    completed_at: datetime | None
    version: int
    created_at: datetime
    updated_at: datetime


class TaskActionOut(BaseModel):
    task: TaskOut


class TaskCompleteOut(BaseModel):
    task: TaskOut
    progress: ProgressRecordOut
    schedule_updated: bool = False


class DependencyCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    depends_on_task_id: UUID
    dependency_type: DependencyType = "blocks"


class DependencyOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    task_id: UUID
    depends_on_task_id: UUID
    dependency_type: str
    created_at: datetime


class DependencyListOut(BaseModel):
    dependencies: list[DependencyOut]


class ChecklistItemCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Title
    subtitle: str | None = Field(default=None, max_length=200)
    completed: bool = False
    position: int | None = Field(default=None, ge=0)


class ChecklistItemUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Title | None = None
    subtitle: str | None = Field(default=None, max_length=200)
    completed: bool | None = None
    position: int | None = Field(default=None, ge=0)


class ChecklistItemOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    task_id: UUID
    title: str
    subtitle: str | None
    completed: bool
    position: int
    created_at: datetime
    updated_at: datetime
