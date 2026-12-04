from datetime import date
from uuid import UUID

from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base, OwnedMixin


class WeeklyTarget(OwnedMixin, Base):
    """Mirrors supabase/migrations/20261204000005_weekly_targets.sql (B2)."""

    __tablename__ = "weekly_targets"

    goal_id: Mapped[UUID]
    week_start: Mapped[date]
    metric: Mapped[str]
    target_value: Mapped[int]
    version: Mapped[int] = mapped_column(server_default="1")
