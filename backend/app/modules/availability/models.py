from datetime import date, time

from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base, OwnedMixin


class AvailabilityRule(OwnedMixin, Base):
    """Mirrors supabase/migrations/20261204000001_fixed_schedule.sql (B2)."""

    __tablename__ = "availability_rules"

    weekday: Mapped[int]
    start_time: Mapped[time]
    end_time: Mapped[time]
    kind: Mapped[str] = mapped_column(server_default="available")
    valid_from: Mapped[date | None]
    valid_until: Mapped[date | None]
    is_active: Mapped[bool] = mapped_column(server_default="true")
