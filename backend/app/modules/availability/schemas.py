from datetime import date, datetime, time
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

Kind = Literal["available", "blocked", "sleep"]


class RuleCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    weekday: int = Field(ge=1, le=7)
    start_time: time
    end_time: time
    kind: Kind = "available"
    valid_from: date | None = None
    valid_until: date | None = None
    is_active: bool = True


class RuleUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    weekday: int | None = Field(default=None, ge=1, le=7)
    start_time: time | None = None
    end_time: time | None = None
    kind: Kind | None = None
    valid_from: date | None = None
    valid_until: date | None = None
    is_active: bool | None = None


class RuleOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    weekday: int
    start_time: time
    end_time: time
    kind: str
    valid_from: date | None
    valid_until: date | None
    is_active: bool


class FreeWindow(BaseModel):
    start_at: datetime
    end_at: datetime
    minutes: int
