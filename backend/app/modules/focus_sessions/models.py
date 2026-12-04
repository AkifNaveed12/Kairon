from datetime import datetime
from uuid import UUID

from sqlalchemy import ForeignKey, func
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base, OwnedMixin


class FocusSession(OwnedMixin, Base):
    """Mirrors supabase/migrations/20261204000006_tasks_focus.sql (B2)."""

    __tablename__ = "focus_sessions"

    task_id: Mapped[UUID | None] = mapped_column(ForeignKey("tasks.id", ondelete="SET NULL"))
    schedule_block_id: Mapped[UUID | None]
    status: Mapped[str] = mapped_column(server_default="active")
    started_at: Mapped[datetime] = mapped_column(server_default=func.now())
    paused_at: Mapped[datetime | None]
    paused_total_seconds: Mapped[int] = mapped_column(server_default="0")
    finished_at: Mapped[datetime | None]
    planned_minutes: Mapped[int]
    actual_minutes: Mapped[int | None]
    note: Mapped[str | None]
    version: Mapped[int] = mapped_column(server_default="1")
