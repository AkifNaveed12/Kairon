from datetime import datetime
from typing import Any
from uuid import UUID

from sqlalchemy import ARRAY, Text, func
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base


class Profile(Base):
    """Mirrors supabase/migrations/*_profiles_audit_jobs.sql — the migration is the source of truth (B2)."""

    __tablename__ = "profiles"

    id: Mapped[UUID] = mapped_column(primary_key=True)
    display_name: Mapped[str | None]
    avatar_url: Mapped[str | None]
    timezone: Mapped[str] = mapped_column(server_default="UTC")
    domains: Mapped[list[str]] = mapped_column(ARRAY(Text), server_default="{}")
    onboarding_completed: Mapped[bool] = mapped_column(server_default="false")
    preferences: Mapped[dict[str, Any]] = mapped_column(JSONB, server_default="{}")
    planning_version: Mapped[int] = mapped_column(server_default="1")
    version: Mapped[int] = mapped_column(server_default="1")
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(server_default=func.now())
