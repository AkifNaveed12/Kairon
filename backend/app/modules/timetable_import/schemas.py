from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.modules.calendar.schemas import CalendarEventOut
from app.modules.profile.preferences import parse_hhmm

EventStatus = Literal["ok", "conflict"]


def _clean(v: str | None) -> str | None:
    if v is None:
        return None
    s = " ".join(v.strip().split())
    return s or None


def _hhmm(v: str) -> str:
    parsed = parse_hhmm(v)
    return f"{parsed.hour:02d}:{parsed.minute:02d}"


class TimetableImportByFileIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    file_id: UUID


class ModelTimetableEvent(BaseModel):
    """Strict output schema for a single class/event returned by Gemini Vision."""

    model_config = ConfigDict(extra="forbid")

    title: str = Field(min_length=1, max_length=120)
    weekday: int = Field(ge=1, le=7)
    start_time: str
    end_time: str
    location: str | None = Field(default=None, max_length=120)

    @field_validator("title")
    @classmethod
    def _strip_title(cls, v: str) -> str:
        s = _clean(v)
        if not s:
            raise ValueError("Title cannot be blank.")
        return s[:120]

    @field_validator("location")
    @classmethod
    def _strip_loc(cls, v: str | None) -> str | None:
        return _clean(v)

    @field_validator("start_time", "end_time")
    @classmethod
    def _valid_hhmm(cls, v: str) -> str:
        return _hhmm(v)


class ModelTimetablePayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    events: list[ModelTimetableEvent] = Field(max_length=100)


class ExtractedTimetableEvent(BaseModel):
    id: str
    title: str = Field(min_length=1, max_length=120)
    weekday: int = Field(ge=1, le=7)
    start_time: str
    end_time: str
    location: str | None = Field(default=None, max_length=120)
    status: EventStatus = "ok"
    conflicts: list[str] = Field(default_factory=list)

    @field_validator("start_time", "end_time")
    @classmethod
    def _valid_hhmm(cls, v: str) -> str:
        return _hhmm(v)


class TimetableImportOut(BaseModel):
    import_id: UUID
    file_id: UUID
    job_id: UUID | None = None
    status: str
    deduplicated: bool = False
    events: list[ExtractedTimetableEvent] = Field(default_factory=list)
    errors: list[str] = Field(default_factory=list)
    created_at: datetime


class ConfirmEventItem(BaseModel):
    model_config = ConfigDict(extra="forbid")

    id: str | None = Field(default=None, max_length=64)
    title: str = Field(min_length=1, max_length=120)
    weekday: int = Field(ge=1, le=7)
    start_time: str
    end_time: str
    location: str | None = Field(default=None, max_length=120)

    @field_validator("start_time", "end_time")
    @classmethod
    def _valid_hhmm(cls, v: str) -> str:
        return _hhmm(v)


class TimetableConfirmIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    event_ids: list[str] | None = None
    events: list[ConfirmEventItem] | None = None
    replace_previous: bool = False  # remove classes saved by earlier timetable imports first


class TimetableConfirmOut(BaseModel):
    import_id: UUID
    status: str
    created_count: int
    events: list[CalendarEventOut]
    schedule_updated: bool = False
