import asyncio
import logging

from fastapi import APIRouter
from sqlalchemy import text

from app.core.database import get_engine
from app.core.errors import AppError

router = APIRouter(tags=["health"])
log = logging.getLogger(__name__)


@router.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}


@router.get("/ready")
async def ready() -> dict[str, str]:
    """Read-only DB check; also the Supabase keep-alive target (B11)."""
    try:
        async with asyncio.timeout(8):
            async with get_engine().connect() as conn:
                await conn.execute(text("select 1"))
    except Exception:
        log.warning("readiness check failed")
        raise AppError(503, "DEPENDENCY_UNAVAILABLE", "Database is unavailable.") from None
    return {"status": "ready"}
