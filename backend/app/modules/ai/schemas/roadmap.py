from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.modules.ai.prompts.voice import _CONTROL_CHARS
from app.modules.ai.schemas.voice import Priority, _clean_text, _normalize_hhmm
from app.modules.resources.schemas import ResourceType

AssistantActionType = Literal["none", "reschedule", "goal", "task", "availability", "roadmap_draft"]


class RoadmapExtractIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    goal_id: UUID | None = None
    goal: str | None = Field(default=None, max_length=160)
    text: str | None = Field(default=None, max_length=6000)
    context: str | None = Field(default=None, max_length=6000)
    file_id: UUID | None = None
    source_url: str | None = Field(default=None, max_length=2048)

    @field_validator("goal", "text", "context")
    @classmethod
    def _clean(cls, v: str | None) -> str | None:
        if v is None:
            return None
        cleaned = _CONTROL_CHARS.sub(" ", v).strip()
        return " ".join(cleaned.split()) or None


class RoadmapExtractJobOut(BaseModel):
    job_id: UUID
    status: str = "queued"


class ModelRoadmapItem(BaseModel):
    model_config = ConfigDict(extra="forbid")

    ref: str = Field(min_length=1, max_length=32)
    parent_ref: str | None = Field(default=None, max_length=32)
    title: str = Field(min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=1000)
    estimated_minutes: int | None = Field(default=None, ge=15, le=2400)
    depends_on: list[str] = Field(default_factory=list, max_length=15)

    @field_validator("ref", "title")
    @classmethod
    def _strip_required(cls, v: str) -> str:
        s = _clean_text(v)
        if not s:
            raise ValueError("Cannot be blank.")
        return s

    @field_validator("parent_ref", "description")
    @classmethod
    def _strip_opt(cls, v: str | None) -> str | None:
        return _clean_text(v)


class ModelRoadmapResource(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str = Field(min_length=1, max_length=120)
    url: str | None = Field(default=None, max_length=2048)
    type: ResourceType = "website"

    @field_validator("title")
    @classmethod
    def _strip_title(cls, v: str) -> str:
        s = _clean_text(v)
        if not s:
            raise ValueError("Title cannot be blank.")
        return s[:120]


class ModelRoadmapBody(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str = Field(min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=400)
    items: list[ModelRoadmapItem] = Field(default_factory=list, max_length=60)
    resources: list[ModelRoadmapResource] = Field(default_factory=list, max_length=20)

    @field_validator("title")
    @classmethod
    def _strip_title(cls, v: str) -> str:
        s = _clean_text(v)
        if not s:
            raise ValueError("Title cannot be blank.")
        return s[:120]

    @field_validator("description")
    @classmethod
    def _strip_desc(cls, v: str | None) -> str | None:
        s = _clean_text(v)
        return s[:400] if s else None


class ModelRoadmapOutput(BaseModel):
    model_config = ConfigDict(extra="forbid")

    summary: str = Field(min_length=2, max_length=240)
    confidence: float = Field(default=0.75, ge=0.0, le=1.0)
    needs_clarification: bool = False
    clarification_question: str | None = Field(default=None, max_length=240)
    roadmap: ModelRoadmapBody


class AssistantIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    message: str = Field(min_length=2, max_length=2000)
    goal_id: UUID | None = None

    @field_validator("message")
    @classmethod
    def _strip_msg(cls, v: str) -> str:
        s = _clean_text(v)
        if not s or len(s) < 2:
            raise ValueError("Enter a question or planning request.")
        return s


class AssistantActionData(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str | None = Field(default=None, max_length=120)
    description: str | None = Field(default=None, max_length=400)
    priority: Priority = "normal"
    preferred_duration_minutes: int | None = Field(default=None, ge=5, le=600)
    target_window_weeks: int | None = Field(default=None, ge=1, le=104)
    weekdays: list[int] | None = None
    start_time: str | None = None
    end_time: str | None = None

    @field_validator("title", "description")
    @classmethod
    def _strip_opt(cls, v: str | None) -> str | None:
        return _clean_text(v)

    @field_validator("start_time", "end_time")
    @classmethod
    def _valid_hhmm(cls, v: str | None) -> str | None:
        return _normalize_hhmm(v)


class ModelAssistantAction(BaseModel):
    model_config = ConfigDict(extra="forbid")

    type: AssistantActionType = "none"
    summary: str | None = Field(default=None, max_length=240)
    confidence: float = Field(default=0.75, ge=0.0, le=1.0)
    data: AssistantActionData = Field(default_factory=AssistantActionData)


class ModelAssistantOutput(BaseModel):
    model_config = ConfigDict(extra="forbid")

    answer: str = Field(min_length=2, max_length=800)
    needs_clarification: bool = False
    clarification_question: str | None = Field(default=None, max_length=240)
    action: ModelAssistantAction = Field(default_factory=ModelAssistantAction)


class AssistantOut(BaseModel):
    answer: str
    needs_clarification: bool = False
    clarification_question: str | None = None
    proposal_id: UUID | None = None
    status: str | None = None
    action: ModelAssistantAction
