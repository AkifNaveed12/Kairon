from datetime import datetime
from typing import Any
from uuid import UUID

from sqlalchemy import ForeignKey, func
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base, OwnedMixin


class Task(OwnedMixin, Base):
    """Mirrors supabase/migrations/20261204000006_tasks_focus.sql (B2)."""

    __tablename__ = "tasks"

    goal_id: Mapped[UUID | None] = mapped_column(ForeignKey("goals.id", ondelete="CASCADE"))
    roadmap_item_id: Mapped[UUID | None] = mapped_column(ForeignKey("roadmap_items.id", ondelete="SET NULL"))
    weekly_target_id: Mapped[UUID | None] = mapped_column(ForeignKey("weekly_targets.id", ondelete="SET NULL"))
    title: Mapped[str]
    description: Mapped[str | None]
    status: Mapped[str] = mapped_column(server_default="todo")
    priority: Mapped[str] = mapped_column(server_default="normal")
    original_estimate_minutes: Mapped[int] = mapped_column(server_default="45")
    remaining_minutes: Mapped[int] = mapped_column(server_default="45")
    actual_minutes: Mapped[int] = mapped_column(server_default="0")
    deadline: Mapped[datetime | None]
    preferred_time: Mapped[str | None]
    energy: Mapped[str | None]
    is_locked: Mapped[bool] = mapped_column(server_default="false")
    note: Mapped[str | None]
    completed_at: Mapped[datetime | None]
    version: Mapped[int] = mapped_column(server_default="1")


class TaskDependency(Base):
    __tablename__ = "task_dependencies"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    task_id: Mapped[UUID] = mapped_column(ForeignKey("tasks.id", ondelete="CASCADE"))
    depends_on_task_id: Mapped[UUID] = mapped_column(ForeignKey("tasks.id", ondelete="CASCADE"))
    dependency_type: Mapped[str] = mapped_column(server_default="blocks")
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())


class TaskChecklistItem(OwnedMixin, Base):
    __tablename__ = "task_checklist_items"

    task_id: Mapped[UUID] = mapped_column(ForeignKey("tasks.id", ondelete="CASCADE"))
    title: Mapped[str]
    subtitle: Mapped[str | None]
    completed: Mapped[bool] = mapped_column(server_default="false")
    position: Mapped[int]
