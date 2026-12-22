from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

from app.modules.profile.schemas import LifeDomain
from app.shared.validation import Title

Priority = Literal["low", "normal", "high"]
Status = Literal["active", "planned", "completed", "paused", "archived"]


class GoalCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Title
    description: str | None = Field(default=None, max_length=5000)
    category: LifeDomain | None = None
    target_date: date | None = None
    priority: Priority = "normal"
    status: Literal["active", "planned"] = "active"
    weekly_target_minutes: int | None = Field(default=None, ge=15, le=5040)  # e.g. 600 = 10 h/week


class GoalUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Title | None = None
    description: str | None = Field(default=None, max_length=5000)
    category: LifeDomain | None = None
    target_date: date | None = None
    priority: Priority | None = None
    status: Status | None = None
    weekly_target_minutes: int | None = Field(default=None, ge=15, le=5040)  # e.g. 600 = 10 h/week
    version: int | None = Field(default=None, ge=1)


class GoalOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    title: str
    description: str | None
    category: str | None
    target_date: date | None
    priority: str
    status: str
    completed_at: datetime | None
    weekly_target_minutes: int | None = None
    version: int
    created_at: datetime
    updated_at: datetime
