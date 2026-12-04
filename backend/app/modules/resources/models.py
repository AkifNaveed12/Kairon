from typing import Any
from uuid import UUID

from sqlalchemy import func
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base, OwnedMixin


class Resource(OwnedMixin, Base):
    """Mirrors supabase/migrations/20261204000004_resources.sql (B2)."""

    __tablename__ = "resources"

    title: Mapped[str]
    url: Mapped[str | None]
    type: Mapped[str]
    provider: Mapped[str | None]
    progress_percent: Mapped[int] = mapped_column(server_default="0")
    metadata_: Mapped[dict[str, Any]] = mapped_column("metadata", JSONB, server_default="{}")


class ResourceLink(Base):
    __tablename__ = "resource_links"

    id: Mapped[UUID] = mapped_column(primary_key=True, server_default=func.gen_random_uuid())
    user_id: Mapped[UUID]
    resource_id: Mapped[UUID]
    goal_id: Mapped[UUID | None]
    roadmap_item_id: Mapped[UUID | None]
