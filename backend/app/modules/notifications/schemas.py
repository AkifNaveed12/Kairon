from datetime import datetime, time
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, model_validator

Category = Literal[
    "schedule_change", "weekly_review", "missed_session", "deadline_warning", "session_reminder", "integration"
]
CATEGORIES: tuple[str, ...] = Category.__args__  # type: ignore[attr-defined]


class NotificationOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    category: Category
    title: str
    body: str | None
    payload: dict[str, Any]
    deep_link: str | None
    read_at: datetime | None
    created_at: datetime
    visible_at: datetime


class NotificationFeedOut(BaseModel):
    items: list[NotificationOut]
    unread_count: int


class PreferencesOut(BaseModel):
    disabled_categories: list[Category] = Field(default_factory=list)
    quiet_hours_start: time | None = None  # local time in the profile timezone
    quiet_hours_end: time | None = None


class PreferencesIn(PreferencesOut):
    model_config = ConfigDict(extra="forbid")

    disabled_categories: list[Category] = Field(default_factory=list, max_length=6)

    @model_validator(mode="after")
    def _both_or_neither(self) -> "PreferencesIn":
        if (self.quiet_hours_start is None) != (self.quiet_hours_end is None):
            raise ValueError("Set both quiet-hours times, or neither.")
        if self.quiet_hours_start is not None and self.quiet_hours_start == self.quiet_hours_end:
            raise ValueError("Quiet hours need different start and end times.")
        return self
