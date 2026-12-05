from datetime import date, datetime
from uuid import UUID

from sqlalchemy import func, text
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base


class DailyAnalyticsSnapshot(Base):
    """Mirrors supabase/migrations/20261205000011_analytics.sql."""

    __tablename__ = "daily_analytics_snapshots"

    user_id: Mapped[UUID] = mapped_column(primary_key=True)
    metric_date: Mapped[date] = mapped_column(primary_key=True)
    timezone: Mapped[str] = mapped_column(server_default=text("'UTC'"))
    planned_minutes: Mapped[int] = mapped_column(server_default=text("0"))
    actual_minutes: Mapped[int] = mapped_column(server_default=text("0"))
    available_minutes: Mapped[int] = mapped_column(server_default=text("0"))
    completed_sessions: Mapped[int] = mapped_column(server_default=text("0"))
    missed_sessions: Mapped[int] = mapped_column(server_default=text("0"))
    rescheduled_sessions: Mapped[int] = mapped_column(server_default=text("0"))
    computed_at: Mapped[datetime] = mapped_column(server_default=func.now())
