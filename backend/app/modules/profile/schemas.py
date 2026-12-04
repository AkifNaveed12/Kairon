from datetime import datetime
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.shared.validation import IanaTimezone

LifeDomain = Literal["studies", "learning", "work", "personal", "fitness", "projects"]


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
    timezone: IanaTimezone | None = None
    domains: list[LifeDomain] | None = Field(default=None, max_length=6)
    # shortcut: client-set until POST /onboarding/complete owns this flag (planning.md Phase 8).
    onboarding_completed: bool | None = None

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
