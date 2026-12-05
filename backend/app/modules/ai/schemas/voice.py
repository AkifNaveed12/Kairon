from datetime import datetime, time
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.modules.profile.preferences import parse_hhmm

IntentType = Literal["goal", "task", "availability", "roadmap_draft"]
Priority = Literal["low", "normal", "high"]


def _clean_text(v: str | None) -> str | None:
    if v is None:
        return None
    stripped = " ".join(v.strip().split())
    return stripped or None


def _normalize_hhmm(v: str | None) -> str | None:
    if v is None:
        return None
    parsed = parse_hhmm(v)
    return f"{parsed.hour:02d}:{parsed.minute:02d}"


class VoiceTranscribeOut(BaseModel):
    transcript: str
    duration_seconds: float | None = None
    language: str | None = None


class VoiceParseIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    transcript: str = Field(min_length=2, max_length=2000)
    goal_id: UUID | None = None
    context_hint: IntentType | None = None

    @field_validator("transcript")
    @classmethod
    def _not_blank(cls, v: str) -> str:
        cleaned = " ".join(v.strip().split())
        if len(cleaned) < 2:
            raise ValueError("Speak or enter a little more detail.")
        return cleaned


class VoiceIntentData(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str = Field(min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=2000)
    priority: Priority = "normal"
    preferred_duration_minutes: int | None = Field(default=None, ge=5, le=600)
    target_window_weeks: int | None = Field(default=None, ge=1, le=104)
    weekdays: list[int] | None = None
    start_time: str | None = None
    end_time: str | None = None
    goal_id: UUID | None = None

    @field_validator("title")
    @classmethod
    def _strip_title(cls, v: str) -> str:
        cleaned = _clean_text(v)
        if not cleaned:
            raise ValueError("Title cannot be blank.")
        return cleaned[:120]

    @field_validator("description")
    @classmethod
    def _strip_desc(cls, v: str | None) -> str | None:
        return _clean_text(v)

    @field_validator("weekdays")
    @classmethod
    def _valid_weekdays(cls, v: list[int] | None) -> list[int] | None:
        if v is None:
            return None
        deduped = sorted(set(v))
        for day in deduped:
            if day < 1 or day > 7:
                raise ValueError("Weekdays must be between 1 (Mon) and 7 (Sun).")
        return deduped or None

    @field_validator("start_time", "end_time")
    @classmethod
    def _valid_hhmm(cls, v: str | None) -> str | None:
        return _normalize_hhmm(v)


class VoiceIntentPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    type: IntentType
    data: VoiceIntentData


class ModelVoiceOutput(BaseModel):
    """Strict outer schema validated against untrusted LLM JSON output (doc 13 §22-24)."""

    model_config = ConfigDict(extra="forbid")

    summary: str = Field(min_length=2, max_length=240)
    confidence: float = Field(default=0.75, ge=0.0, le=1.0)
    needs_clarification: bool = False
    clarification_question: str | None = Field(default=None, max_length=240)
    intent: VoiceIntentPayload


class VoiceParseOut(BaseModel):
    proposal_id: UUID
    status: str
    expires_at: datetime
    summary: str
    confidence: float
    needs_clarification: bool
    clarification_question: str | None = None
    intent: VoiceIntentPayload


class ProposalConfirmIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str | None = Field(default=None, min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=2000)
    goal_id: UUID | None = None
    priority: Priority | None = None
    preferred_duration_minutes: int | None = Field(default=None, ge=5, le=600)
    target_window_weeks: int | None = Field(default=None, ge=1, le=104)
    weekdays: list[int] | None = None
    start_time: str | None = None
    end_time: str | None = None
    selected_refs: list[str] | None = Field(default=None, max_length=60)
    goal_title: str | None = Field(default=None, min_length=1, max_length=120)

    @field_validator("start_time", "end_time")
    @classmethod
    def _valid_hhmm(cls, v: str | None) -> str | None:
        return _normalize_hhmm(v)

    @field_validator("weekdays")
    @classmethod
    def _valid_weekdays(cls, v: list[int] | None) -> list[int] | None:
        return VoiceIntentData._valid_weekdays(v)


class ProposalConfirmOut(BaseModel):
    proposal_id: UUID
    status: str
    entity_type: str
    entity_id: UUID | None = None
    applied: dict[str, Any]


class ProposalOut(BaseModel):
    proposal_id: UUID
    proposal_type: str
    source: str
    status: str
    confidence: float
    summary: str
    payload: dict[str, Any]
    applied_entity_id: UUID | None = None
    expires_at: datetime
    created_at: datetime


def parse_time_hhmm(value: str) -> time:
    parsed = parse_hhmm(value)
    return time(parsed.hour, parsed.minute)
