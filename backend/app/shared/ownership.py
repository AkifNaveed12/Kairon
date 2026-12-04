from typing import Any
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError


async def get_owned[M](db: AsyncSession, model: type[M], obj_id: UUID, user_id: UUID, code: str) -> M:
    """Loads a row only if it belongs to the user; otherwise 404 — never reveal other users' ids (API spec §16)."""
    row = (
        await db.execute(select(model).where(model.id == obj_id, model.user_id == user_id))  # type: ignore[attr-defined]
    ).scalar_one_or_none()
    if row is None:
        raise AppError(404, code, "Resource was not found.")
    return row


def apply_changes(row: Any, changes: dict[str, Any]) -> None:
    for key, value in changes.items():
        setattr(row, key, value)
