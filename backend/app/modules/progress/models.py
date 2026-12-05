from datetime import datetime
from typing import Any
from uuid import UUID

from sqlalchemy import ForeignKey, func, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base


class ProgressRecord(Base):
    """Mirrors supabase/migrations/20261204000006_tasks_focus.sql (B2)."""

    __tablename__ = "progress_records"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    task_id: Mapped[UUID | None] = mapped_column(ForeignKey("tasks.id", ondelete="SET NULL"))
    goal_id: Mapped[UUID | None] = mapped_column(ForeignKey("goals.id", ondelete="CASCADE"))
    schedule_block_id: Mapped[UUID | None]
    focus_session_id: Mapped[UUID | None] = mapped_column(ForeignKey("focus_sessions.id", ondelete="SET NULL"))
    planned_minutes: Mapped[int]
    actual_minutes: Mapped[int]
    remaining_minutes: Mapped[int]
    status: Mapped[str]
    recorded_at: Mapped[datetime] = mapped_column(server_default=func.now())
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())


class ActivityRecord(Base):
    """Mirrors supabase/migrations/20261204000006_tasks_focus.sql (B2)."""

    __tablename__ = "activity_records"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    task_id: Mapped[UUID | None] = mapped_column(ForeignKey("tasks.id", ondelete="SET NULL"))
    goal_id: Mapped[UUID | None] = mapped_column(ForeignKey("goals.id", ondelete="CASCADE"))
    activity_type: Mapped[str]
    metadata_: Mapped[dict[str, Any]] = mapped_column("metadata", JSONB, server_default=text("'{}'::jsonb"))
    # Phase 16: provider evidence (GitHub commits), deduplicated by (user_id, provider, external_id).
    provider: Mapped[str | None] = mapped_column(default=None)
    external_id: Mapped[str | None] = mapped_column(default=None)
    occurred_at: Mapped[datetime | None] = mapped_column(default=None)
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())
