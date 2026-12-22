from datetime import date, datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

from app.modules.goals.schemas import Priority
from app.modules.profile.schemas import LifeDomain
from app.shared.validation import Title


class OnboardingGoalIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Title
    category: LifeDomain | None = None
    target_date: date | None = None
    priority: Priority = "normal"
    roadmap_description: str | None = Field(default=None, max_length=400)
    task_titles: list[Title] = Field(default_factory=list, max_length=20)
    weekly_target_minutes: int | None = Field(default=None, ge=15, le=5040)  # e.g. 600 = 10 h/week


class OnboardingCompleteIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    domains: list[LifeDomain] | None = Field(default=None, max_length=12)
    goals: list[OnboardingGoalIn] = Field(default_factory=list, max_length=12)
    start: datetime | None = None
    end: datetime | None = None


class OnboardingCompleteOut(BaseModel):
    job_id: UUID
    status: str
    onboarding_completed: bool
