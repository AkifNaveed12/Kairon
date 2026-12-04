from datetime import date, datetime
from uuid import UUID

from sqlalchemy import ForeignKey
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base, OwnedMixin


class Roadmap(OwnedMixin, Base):
    """Mirrors supabase/migrations/20261204000003_roadmaps.sql (B2)."""

    __tablename__ = "roadmaps"

    goal_id: Mapped[UUID] = mapped_column(ForeignKey("goals.id", ondelete="CASCADE"))
    title: Mapped[str]
    description: Mapped[str | None]
    status: Mapped[str] = mapped_column(server_default="active")
    target_date: Mapped[date | None]


class RoadmapItem(OwnedMixin, Base):
    __tablename__ = "roadmap_items"

    roadmap_id: Mapped[UUID] = mapped_column(ForeignKey("roadmaps.id", ondelete="CASCADE"))
    parent_item_id: Mapped[UUID | None]
    title: Mapped[str]
    description: Mapped[str | None]
    position: Mapped[int]
    status: Mapped[str] = mapped_column(server_default="todo")
    estimated_minutes: Mapped[int | None]
    target_date: Mapped[date | None]
    completed_at: Mapped[datetime | None]
    version: Mapped[int] = mapped_column(server_default="1")


class RoadmapItemPrerequisite(Base):
    __tablename__ = "roadmap_item_prerequisites"

    item_id: Mapped[UUID] = mapped_column(primary_key=True)
    prerequisite_id: Mapped[UUID] = mapped_column(primary_key=True)
    user_id: Mapped[UUID]
