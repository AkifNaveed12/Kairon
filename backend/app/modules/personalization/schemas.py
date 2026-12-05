from datetime import datetime
from typing import Any
from uuid import UUID

from pydantic import BaseModel, ConfigDict


class BehaviorSignalOut(BaseModel):
    signal_type: str
    label: str
    summary: str
    confidence: str
    sample_count: int
    window_days: int
    value: Any = None


class ProposalOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    category: str
    title: str
    explanation: str
    recommended_patch: dict[str, Any]
    evidence: dict[str, Any]
    status: str
    created_at: datetime
    decided_at: datetime | None = None


class PersonalizationStateOut(BaseModel):
    enabled: bool
    preferred_window: str | None = None
    window_confidence: str | None = None
    effective_session_minutes: int | None = None
    estimate_bias_ratio: float | None = None
    completion_rate: float | None = None
    sample_count: int
    signals: list[BehaviorSignalOut]
    proposals: list[ProposalOut]
    last_computed_at: datetime | None = None


class PersonalizationSettingsIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    enabled: bool


class ProposalDecisionOut(BaseModel):
    proposal: ProposalOut
    applied_to_preferences: bool
