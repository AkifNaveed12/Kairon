from datetime import date, datetime
from typing import Literal, Self
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, model_validator

from app.shared.validation import IanaTimezone, Title

Weekday = Literal[1, 2, 3, 4, 5, 6, 7]


class _EventFields(BaseModel):
    model_config = ConfigDict(extra="forbid")

    @model_validator(mode="after")
    def _weekdays_unique(self) -> Self:
        weekdays = getattr(self, "recurrence_weekdays", None)
        if weekdays is not None and len(set(weekdays)) != len(weekdays):
            raise ValueError("recurrence_weekdays must be unique.")
        return self


class CalendarEventCreate(_EventFields):
    title: Title
    location: str | None = Field(default=None, max_length=200)
    start_at: AwareDatetime
    end_at: AwareDatetime
    timezone: IanaTimezone | None = None  # defaults to the profile timezone
    recurrence_weekdays: list[Weekday] | None = Field(default=None, min_length=1, max_length=7)
    recurrence_until: date | None = None
    is_fixed: bool = True


class CalendarEventUpdate(_EventFields):
    title: Title | None = None
    location: str | None = Field(default=None, max_length=200)
    start_at: AwareDatetime | None = None
    end_at: AwareDatetime | None = None
    timezone: IanaTimezone | None = None
    recurrence_weekdays: list[Weekday] | None = Field(default=None, min_length=1, max_length=7)
    recurrence_until: date | None = None
    is_fixed: bool | None = None
    version: int | None = Field(default=None, ge=1)  # optimistic concurrency; mismatch → 409


class CalendarEventOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    title: str
    location: str | None
    start_at: datetime
    end_at: datetime
    timezone: str
    recurrence_weekdays: list[int] | None
    recurrence_until: date | None
    is_fixed: bool
    source: str
    version: int
    created_at: datetime
    updated_at: datetime


class OccurrenceOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    event_id: UUID | None
    title: str
    start_at: datetime
    end_at: datetime
    is_fixed: bool
    source: str
    recurring: bool
