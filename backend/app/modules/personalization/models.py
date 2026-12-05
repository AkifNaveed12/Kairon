from datetime import datetime
from decimal import Decimal
from typing import Any
from uuid import UUID

from sqlalchemy import func, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base


class PersonalizationProfile(Base):
    """Mirrors supabase/migrations/20261205000010_personalization.sql."""

    __tablename__ = "personalization_profiles"

    user_id: Mapped[UUID] = mapped_column(primary_key=True)
    enabled: Mapped[bool] = mapped_column(server_default=text("true"))
    preferred_window: Mapped[str | None]
    window_confidence: Mapped[str | None]
    effective_session_minutes: Mapped[int | None]
    estimate_bias_ratio: Mapped[Decimal | None]
    completion_rate: Mapped[Decimal | None]
    sample_count: Mapped[int] = mapped_column(server_default=text("0"))
    signals: Mapped[list[dict[str, Any]]] = mapped_column(JSONB, server_default=text("'[]'::jsonb"))
    last_computed_at: Mapped[datetime | None]
    updated_at: Mapped[datetime] = mapped_column(server_default=func.now(), onupdate=func.now())


class PersonalizationProposal(Base):
    __tablename__ = "personalization_proposals"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    category: Mapped[str]
    title: Mapped[str]
    explanation: Mapped[str]
    recommended_patch: Mapped[dict[str, Any]] = mapped_column(JSONB, server_default="{}")
    evidence: Mapped[dict[str, Any]] = mapped_column(JSONB, server_default="{}")
    status: Mapped[str] = mapped_column(server_default=text("'pending'"))
    dedupe_key: Mapped[str]
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())
    decided_at: Mapped[datetime | None]
