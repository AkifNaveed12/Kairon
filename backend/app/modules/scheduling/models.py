from datetime import datetime
from typing import Any
from uuid import UUID

from sqlalchemy import ForeignKey, func, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base, OwnedMixin


class ScheduleRun(OwnedMixin, Base):
    """Mirrors supabase/migrations/20261204000007_scheduler_v1.sql (B2)."""

    __tablename__ = "schedule_runs"

    status: Mapped[str] = mapped_column(server_default="running")
    reason: Mapped[str]
    window_start: Mapped[datetime]
    window_end: Mapped[datetime]
    input_hash: Mapped[str | None]
    blocks_created: Mapped[int] = mapped_column(server_default="0")
    blocks_updated: Mapped[int] = mapped_column(server_default="0")
    blocks_removed: Mapped[int] = mapped_column(server_default="0")
    unscheduled_minutes: Mapped[int] = mapped_column(server_default="0")
    warnings: Mapped[list[dict[str, Any]]] = mapped_column(JSONB, server_default=text("'[]'::jsonb"))
    idempotency_key: Mapped[str | None]
    version: Mapped[int] = mapped_column(server_default="1")


class ScheduleBlock(OwnedMixin, Base):
    """Mirrors supabase/migrations/20261204000007_scheduler_v1.sql (B2)."""

    __tablename__ = "schedule_blocks"

    schedule_run_id: Mapped[UUID | None] = mapped_column(ForeignKey("schedule_runs.id", ondelete="SET NULL"))
    task_id: Mapped[UUID | None] = mapped_column(ForeignKey("tasks.id", ondelete="SET NULL"))
    calendar_event_id: Mapped[UUID | None] = mapped_column(ForeignKey("calendar_events.id", ondelete="CASCADE"))
    title: Mapped[str]
    kind: Mapped[str] = mapped_column(server_default="session")
    status: Mapped[str] = mapped_column(server_default="planned")
    source: Mapped[str] = mapped_column(server_default="scheduler")
    start_at: Mapped[datetime]
    end_at: Mapped[datetime]
    is_locked: Mapped[bool] = mapped_column(server_default="false")
    explain_reason: Mapped[str | None]
    version: Mapped[int] = mapped_column(server_default="1")


class ScheduleChange(Base):
    """Mirrors supabase/migrations/20261204000007_scheduler_v1.sql (B2)."""

    __tablename__ = "schedule_changes"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    schedule_run_id: Mapped[UUID] = mapped_column(ForeignKey("schedule_runs.id", ondelete="CASCADE"))
    block_id: Mapped[UUID | None] = mapped_column(ForeignKey("schedule_blocks.id", ondelete="SET NULL"))
    task_id: Mapped[UUID | None] = mapped_column(ForeignKey("tasks.id", ondelete="SET NULL"))
    action: Mapped[str]
    before_start_at: Mapped[datetime | None]
    before_end_at: Mapped[datetime | None]
    after_start_at: Mapped[datetime | None]
    after_end_at: Mapped[datetime | None]
    reason: Mapped[str]
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())
