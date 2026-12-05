from datetime import datetime
from typing import Any
from uuid import UUID

from sqlalchemy import Numeric, func, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base


class AIInteraction(Base):
    """Mirrors supabase/migrations/20261205000002_ai_voice_proposals.sql."""

    __tablename__ = "ai_interactions"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    interaction_type: Mapped[str]
    provider: Mapped[str]
    model: Mapped[str]
    input_metadata: Mapped[dict[str, Any]] = mapped_column(JSONB, server_default=text("'{}'::jsonb"))
    output_data: Mapped[dict[str, Any]] = mapped_column(JSONB, server_default=text("'{}'::jsonb"))
    status: Mapped[str]
    latency_ms: Mapped[int] = mapped_column(server_default="0")
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())


class AIProposal(Base):
    """Schema-validated AI suggestion requiring explicit user confirmation before domain persistence."""

    __tablename__ = "ai_proposals"

    __mapper_args__: dict[str, Any] = {"eager_defaults": True}

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    proposal_type: Mapped[str]
    source: Mapped[str]
    status: Mapped[str] = mapped_column(server_default="pending_confirmation")
    confidence: Mapped[float] = mapped_column(Numeric(4, 3), server_default="0.500")
    summary: Mapped[str]
    payload: Mapped[dict[str, Any]] = mapped_column(JSONB)
    applied_entity_id: Mapped[UUID | None] = mapped_column(default=None)
    expires_at: Mapped[datetime]
    created_at: Mapped[datetime] = mapped_column(server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(server_default=func.now())
