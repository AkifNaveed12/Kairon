from datetime import datetime
from typing import Any, Literal
from uuid import UUID
from zoneinfo import available_timezones

from pydantic import BaseModel, ConfigDict, Field, field_validator

LifeDomain = Literal["studies", "learning", "work", "personal", "fitness", "projects"]
_TIMEZONES = available_timezones()


class ProfileOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    display_name: str | None
    avatar_url: str | None
    timezone: str
    domains: list[LifeDomain]
    onboarding_completed: bool
    preferences: dict[str, Any]
    created_at: datetime
    updated_at: datetime


class ProfileUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    display_name: str | None = Field(default=None, min_length=1, max_length=80)
    timezone: str | None = Field(default=None, max_length=64)
    domains: list[LifeDomain] | None = Field(default=None, max_length=6)
    # shortcut: client-set until POST /onboarding/complete owns this flag (planning.md Phase 8).
    onboarding_completed: bool | None = None

    @field_validator("display_name")
    @classmethod
    def _strip_name(cls, v: str | None) -> str | None:
        if v is not None and not v.strip():
            raise ValueError("Display name cannot be blank.")
        return v.strip() if v else v

    @field_validator("timezone")
    @classmethod
    def _iana(cls, v: str | None) -> str | None:
        if v is not None and v not in _TIMEZONES:
            raise ValueError("Timezone must be a valid IANA name, e.g. Asia/Karachi.")
        return v

    @field_validator("domains")
    @classmethod
    def _unique(cls, v: list[str] | None) -> list[str] | None:
        if v is not None and len(set(v)) != len(v):
            raise ValueError("Domains must be unique.")
        return v
