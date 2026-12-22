from datetime import datetime
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.modules.profile.preferences import DayMode, PlanningPreferences, parse_hhmm
from app.shared.validation import IanaTimezone

LifeDomain = Literal["studies", "learning", "work", "personal", "fitness", "projects"]


class PlanningPreferencesPatch(BaseModel):
    model_config = ConfigDict(extra="forbid")

    day_mode: DayMode | None = None
    minimum_day_minutes: int | None = Field(default=None, ge=15, le=480)
    normal_day_minutes: int | None = Field(default=None, ge=30, le=720)
    deep_work_day_minutes: int | None = Field(default=None, ge=60, le=960)
    preferred_session_minutes: int | None = Field(default=None, ge=25, le=120)
    break_minutes: int | None = Field(default=None, ge=0, le=60)
    latest_work_time: str | None = None
    sleep_start: str | None = None
    sleep_end: str | None = None
    max_sleep_delay_minutes: int | None = Field(default=None, ge=0, le=120)

    @field_validator("latest_work_time", "sleep_start", "sleep_end")
    @classmethod
    def _valid_hhmm(cls, v: str | None) -> str | None:
        if v is not None:
            parsed = parse_hhmm(v)
            return f"{parsed.hour:02d}:{parsed.minute:02d}"
        return v


class ProfileOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    display_name: str | None
    avatar_url: str | None
    timezone: str
    domains: list[LifeDomain]
    onboarding_completed: bool
    preferences: dict[str, Any]
    planning_version: int = 1
    version: int = 1
    created_at: datetime
    updated_at: datetime

    @field_validator("preferences", mode="before")
    @classmethod
    def _hydrate_prefs(cls, v: dict[str, Any] | None) -> dict[str, Any]:
        return PlanningPreferences.from_raw(v).to_dict()


class ProfileUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    display_name: str | None = Field(default=None, min_length=1, max_length=80)
    timezone: IanaTimezone | None = None
    domains: list[LifeDomain] | None = Field(default=None, max_length=6)
    onboarding_completed: bool | None = None
    preferences: PlanningPreferencesPatch | None = None
    version: int | None = Field(default=None, ge=1)

    @field_validator("display_name")
    @classmethod
    def _strip_name(cls, v: str | None) -> str | None:
        if v is not None and not v.strip():
            raise ValueError("Display name cannot be blank.")
        return v.strip() if v else v

    @field_validator("domains")
    @classmethod
    def _unique(cls, v: list[str] | None) -> list[str] | None:
        if v is not None and len(set(v)) != len(v):
            raise ValueError("Domains must be unique.")
        return v
