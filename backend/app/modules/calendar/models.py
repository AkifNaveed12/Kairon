from datetime import date, datetime

from sqlalchemy import ARRAY, SmallInteger
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base, OwnedMixin


class CalendarEvent(OwnedMixin, Base):
    """Mirrors supabase/migrations/20261204000001_fixed_schedule.sql (B2)."""

    __tablename__ = "calendar_events"

    title: Mapped[str]
    location: Mapped[str | None]
    start_at: Mapped[datetime]
    end_at: Mapped[datetime]
    timezone: Mapped[str]
    recurrence_weekdays: Mapped[list[int] | None] = mapped_column(ARRAY(SmallInteger))
    recurrence_until: Mapped[date | None]
    is_fixed: Mapped[bool] = mapped_column(server_default="true")
    source: Mapped[str] = mapped_column(server_default="manual")
    external_id: Mapped[str | None]
    version: Mapped[int] = mapped_column(server_default="1")
