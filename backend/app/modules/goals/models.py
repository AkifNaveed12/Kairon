from datetime import date, datetime

from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base, OwnedMixin


class Goal(OwnedMixin, Base):
    """Mirrors supabase/migrations/20261204000002_goals.sql (B2)."""

    __tablename__ = "goals"

    title: Mapped[str]
    description: Mapped[str | None]
    category: Mapped[str | None]
    target_date: Mapped[date | None]
    priority: Mapped[str] = mapped_column(server_default="normal")
    status: Mapped[str] = mapped_column(server_default="active")
    completed_at: Mapped[datetime | None]
    weekly_target_minutes: Mapped[int | None]
    version: Mapped[int] = mapped_column(server_default="1")
