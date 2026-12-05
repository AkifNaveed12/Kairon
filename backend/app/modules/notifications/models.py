from datetime import datetime, time
from typing import Any
from uuid import UUID

from sqlalchemy import Text, func, text
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base


class Notification(Base):
    """Mirrors supabase/migrations/20261205000009_notifications.sql."""

    __tablename__ = "notifications"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    category: Mapped[str]
    title: Mapped[str]
    body: Mapped[str | None]
    payload: Mapped[dict[str, Any]] = mapped_column(JSONB, server_default="{}")
    deep_link: Mapped[str | None]
    dedupe_key: Mapped[str]
    visible_at: Mapped[datetime] = mapped_column(server_default=func.now())
    read_at: Mapped[datetime | None]
    dismissed_at: Mapped[datetime | None]
    expires_at: Mapped[datetime]
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())


class NotificationPreferences(Base):
    __tablename__ = "notification_preferences"

    user_id: Mapped[UUID] = mapped_column(primary_key=True)
    disabled_categories: Mapped[list[str]] = mapped_column(ARRAY(Text), server_default=text("'{}'"))
    quiet_hours_start: Mapped[time | None]
    quiet_hours_end: Mapped[time | None]
    updated_at: Mapped[datetime] = mapped_column(server_default=func.now(), onupdate=func.now())
