from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

from app.shared.validation import Title

ItemStatus = Literal["todo", "in_progress", "completed", "skipped"]


class RoadmapCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    goal_id: UUID
    title: Title
    description: str | None = Field(default=None, max_length=400)
    target_date: date | None = None


class RoadmapUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Title | None = None
    description: str | None = Field(default=None, max_length=400)
    status: Literal["active", "completed", "archived"] | None = None
    target_date: date | None = None


class RoadmapOut(BaseModel):
    id: UUID
    goal_id: UUID
    title: str
    description: str | None
    status: str
    target_date: date | None
    items_count: int
    completed_count: int
    progress_percent: int
    created_at: datetime
    updated_at: datetime


class ItemCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    parent_item_id: UUID | None = None
    title: Title
    description: str | None = Field(default=None, max_length=2000)
    position: int | None = Field(default=None, ge=0)  # default: append
    estimated_minutes: int | None = Field(default=None, ge=1, le=100_000)
    target_date: date | None = None


class ItemUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    parent_item_id: UUID | None = None
    title: Title | None = None
    description: str | None = Field(default=None, max_length=2000)
    position: int | None = Field(default=None, ge=0)
    status: ItemStatus | None = None
    estimated_minutes: int | None = Field(default=None, ge=1, le=100_000)
    target_date: date | None = None
    version: int | None = Field(default=None, ge=1)


class ItemOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    roadmap_id: UUID
    parent_item_id: UUID | None
    title: str
    description: str | None
    position: int
    status: str
    estimated_minutes: int | None
    target_date: date | None
    completed_at: datetime | None
    version: int
    prerequisite_ids: list[UUID] = []


class Reorder(BaseModel):
    model_config = ConfigDict(extra="forbid")

    parent_item_id: UUID | None = None
    item_ids: list[UUID] = Field(min_length=1, max_length=500)


class Prerequisites(BaseModel):
    model_config = ConfigDict(extra="forbid")

    prerequisite_ids: list[UUID] = Field(max_length=50)
