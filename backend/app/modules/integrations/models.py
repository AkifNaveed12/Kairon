from datetime import datetime
from typing import Any
from uuid import UUID

from sqlalchemy import ForeignKey, func, text
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column
from sqlalchemy.types import Text

from app.core.database import Base


class Integration(Base):
    """Mirrors supabase/migrations/20261205000005_integrations.sql."""

    __tablename__ = "integrations"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    provider: Mapped[str]
    status: Mapped[str] = mapped_column(server_default="disconnected")
    external_account_id: Mapped[str | None] = mapped_column(default=None)
    scopes: Mapped[list[str]] = mapped_column(ARRAY(Text), server_default=text("'{}'"))
    sync_cursor: Mapped[str | None] = mapped_column(default=None)
    last_sync_at: Mapped[datetime | None] = mapped_column(default=None)
    last_error: Mapped[str | None] = mapped_column(default=None)
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(server_default=func.now())


class IntegrationToken(Base):
    """Encrypted OAuth tokens (never exposed to clients or logs)."""

    __tablename__ = "integration_tokens"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    integration_id: Mapped[UUID] = mapped_column(ForeignKey("integrations.id", ondelete="CASCADE"))
    user_id: Mapped[UUID]
    encrypted_access_token: Mapped[str]
    encrypted_refresh_token: Mapped[str | None] = mapped_column(default=None)
    expires_at: Mapped[datetime | None] = mapped_column(default=None)
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(server_default=func.now())


class GitHubRepoLink(Base):
    """Public repository counted toward a goal (Phase 16, 20261205000006_github.sql)."""

    __tablename__ = "github_repo_links"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    goal_id: Mapped[UUID] = mapped_column(ForeignKey("goals.id", ondelete="CASCADE"))
    repo_full_name: Mapped[str]
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())


class IntegrationImport(Base):
    """External object → Kairon resource/task it was imported as (Phase 18, 20261205000007_notion.sql)."""

    __tablename__ = "integration_imports"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    provider: Mapped[str]
    external_id: Mapped[str]
    target_type: Mapped[str]
    target_id: Mapped[UUID]
    external_edited_at: Mapped[datetime | None]
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(server_default=func.now(), onupdate=func.now())


class YouTubeCache(Base):
    """Shared, server-only cache of public YouTube metadata and searches (Phase 19, 20261205000008_youtube.sql)."""

    __tablename__ = "youtube_cache"

    key: Mapped[str] = mapped_column(primary_key=True)
    data: Mapped[dict[str, Any]] = mapped_column(JSONB)
    fetched_at: Mapped[datetime] = mapped_column(server_default=func.now())


class CalendarExportMapping(Base):
    """Maps internal schedule blocks to Google Calendar event IDs for idempotent export."""

    __tablename__ = "calendar_export_mappings"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    provider: Mapped[str]
    schedule_block_id: Mapped[UUID] = mapped_column(ForeignKey("schedule_blocks.id", ondelete="CASCADE"))
    external_event_id: Mapped[str]
    last_exported_at: Mapped[datetime] = mapped_column(server_default=func.now())
