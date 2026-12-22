from datetime import datetime
from typing import Annotated, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, StringConstraints


class IntegrationOut(BaseModel):
    provider: str
    status: str
    external_account_id: str | None = None
    scopes: list[str] = Field(default_factory=list)
    last_synced_at: datetime | None = None
    last_error: str | None = None


class IntegrationsListOut(BaseModel):
    items: list[IntegrationOut]


class OAuthConnectOut(BaseModel):
    authorization_url: str
    state: str


class GoogleSyncIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    start: datetime | None = None
    end: datetime | None = None
    export_block_ids: list[UUID] = Field(default_factory=list, max_length=50)


class GoogleSyncOut(BaseModel):
    status: str
    created: int = 0
    updated: int = 0
    deleted: int = 0
    exported: int = 0


RepoName = Annotated[str, StringConstraints(max_length=140, pattern=r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$")]


class GitHubRepoOut(BaseModel):
    full_name: str
    private: bool
    pushed_at: datetime | None = None


class GitHubLinksIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    goal_id: UUID
    repos: list[RepoName] = Field(default_factory=list, max_length=20)


class GitHubLinkOut(BaseModel):
    goal_id: UUID
    repo_full_name: str


class SyncQueuedOut(BaseModel):
    job_id: UUID
    status: str


class GitHubSyncOut(BaseModel):
    status: str
    imported: int = 0
    missing_repos: list[str] = Field(default_factory=list)


class GitHubCommitOut(BaseModel):
    repo: str
    message: str
    occurred_at: datetime
    url: str | None = None


class GitHubActivityOut(BaseModel):
    """Evidence of activity, never proof of learning (planning.md §31)."""

    commit_count: int
    repos: list[str]
    recent: list[GitHubCommitOut]


NotionId = Annotated[str, StringConstraints(pattern=r"^[0-9a-fA-F-]{32,36}$")]


class NotionItemOut(BaseModel):
    id: str
    kind: Literal["page", "database"]
    title: str
    url: str | None = None
    edited_at: datetime | None = None
    imported: bool = False  # pages only; a database is re-importable any time to pick up new rows


class NotionSelection(BaseModel):
    model_config = ConfigDict(extra="forbid")

    id: NotionId
    kind: Literal["page", "database"]


class NotionImportIn(BaseModel):
    """Pages become resources; database rows become tasks (optionally under `goal_id`)."""

    model_config = ConfigDict(extra="forbid")

    items: list[NotionSelection] = Field(min_length=1, max_length=50)
    goal_id: UUID | None = None


class NotionImportOut(BaseModel):
    status: str
    created: int = 0
    updated: int = 0
    unchanged: int = 0
    missing: list[str] = Field(default_factory=list)


class YouTubeItemOut(BaseModel):
    kind: Literal["video", "playlist"]
    id: str
    title: str
    channel: str
    url: str
    thumbnail_url: str | None = None
    duration_seconds: int | None = None
    item_count: int | None = None
    saved_resource_id: UUID | None = None  # already in the user's resources


class YouTubeSaveIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    url: str = Field(min_length=1, max_length=2100)
    goal_id: UUID | None = None


class DisconnectOut(BaseModel):
    provider: str
    status: str


class TokenConnectIn(BaseModel):
    """A key the user pastes: Notion internal-integration token, GitHub personal access token or YouTube API key.

    Leaving it empty for Notion connects the server's shared demo workspace.
    """

    model_config = ConfigDict(extra="forbid")

    token: str | None = Field(default=None, min_length=8, max_length=500)


class GoogleIcalIn(BaseModel):
    """Google Calendar → Settings → your calendar → "Secret address in iCal format"."""

    model_config = ConfigDict(extra="forbid")

    url: str = Field(min_length=20, max_length=1000)
