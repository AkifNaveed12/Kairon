from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

Metric = Literal["minutes", "sessions", "items"]


class TargetCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    goal_id: UUID
    week_start: date | None = None  # any day of the week; defaults to the current week in the user's timezone
    metric: Metric = "minutes"
    target_value: int = Field(ge=1, le=100_000)


class TargetUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    target_value: int = Field(ge=1, le=100_000)
    version: int | None = None


class TargetOut(BaseModel):
    id: UUID
    goal_id: UUID
    week_start: date
    metric: str
    target_value: int
    completed_value: int
    progress_percent: int
    version: int
    created_at: datetime
    updated_at: datetime
