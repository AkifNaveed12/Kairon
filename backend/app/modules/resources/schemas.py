import json
from datetime import datetime
from typing import Annotated, Any, Literal
from uuid import UUID

from pydantic import AfterValidator, BaseModel, ConfigDict, Field

from app.modules.resources.domain import normalize_url
from app.shared.validation import Title

ResourceType = Literal["course", "book", "docs", "video", "website", "article"]
Url = Annotated[str, Field(max_length=2100), AfterValidator(normalize_url)]
MAX_METADATA_BYTES = 2000


def _small(value: dict[str, Any]) -> dict[str, Any]:
    if len(json.dumps(value)) > MAX_METADATA_BYTES:
        raise ValueError(f"Metadata can be at most {MAX_METADATA_BYTES} bytes.")
    return value


class _Links(BaseModel):
    goal_ids: list[UUID] = Field(default=[], max_length=50)
    roadmap_item_ids: list[UUID] = Field(default=[], max_length=50)


class ResourceCreate(_Links):
    model_config = ConfigDict(extra="forbid")

    title: Title | None = None  # defaults to the link's host
    url: Url | None = None
    type: ResourceType = "website"
    progress_percent: int = Field(default=0, ge=0, le=100)
    metadata: Annotated[dict[str, Any], AfterValidator(_small)] = {}


class ResourceUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Title | None = None
    url: Url | None = None
    type: ResourceType | None = None
    progress_percent: int | None = Field(default=None, ge=0, le=100)
    metadata: Annotated[dict[str, Any], AfterValidator(_small)] | None = None


class LinksUpdate(_Links):
    model_config = ConfigDict(extra="forbid")


class ResourceOut(BaseModel):
    id: UUID
    title: str
    url: str | None
    type: str
    provider: str | None
    progress_percent: int
    metadata: dict[str, Any]
    goal_ids: list[UUID]
    roadmap_item_ids: list[UUID]
    created_at: datetime
    updated_at: datetime


class ResourceImportIn(BaseModel):
    """S08 "Import links or bookmarks": a pasted reading list / bookmarks export, or an uploaded file."""

    model_config = ConfigDict(extra="forbid")

    text: str | None = Field(default=None, min_length=1, max_length=50_000)
    file_id: UUID | None = None
    goal_id: UUID | None = None


class ImportedResource(BaseModel):
    id: UUID
    title: str
    url: str | None
    type: str


class ResourceImportOut(BaseModel):
    """Returned at once for pasted text; for a file, `job_id` is set and the same shape is the job's result."""

    status: str
    job_id: UUID | None = None
    resources: list[ImportedResource] = []
    created_count: int = 0
    linked_count: int = 0
