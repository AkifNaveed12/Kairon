import asyncio
import logging
import time

from fastapi import APIRouter
from sqlalchemy import text

from app.core.database import get_engine
from app.core.errors import AppError

router = APIRouter(tags=["health"])
log = logging.getLogger(__name__)


@router.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}


# /ready is public: without this, a flood of probes would each hold a pool connection and starve real users.
# One check runs at a time and its result is reused for READY_CACHE_SECONDS (at most one DB hit per window).
READY_CACHE_SECONDS = 5.0
_ready_lock = asyncio.Lock()
_ready_state: dict[str, float | bool] = {"checked_at": float("-inf"), "ok": False}


async def _db_ok() -> bool:
    try:
        async with asyncio.timeout(8):
            async with get_engine().connect() as conn:
                await conn.execute(text("select 1"))
        return True
    except Exception:
        log.warning("readiness check failed")
        return False


@router.get("/ready")
async def ready() -> dict[str, str]:
    """Read-only DB check; also the Supabase keep-alive target (B11)."""
    async with _ready_lock:
        if time.monotonic() - float(_ready_state["checked_at"]) >= READY_CACHE_SECONDS:
            _ready_state["ok"] = await _db_ok()
            _ready_state["checked_at"] = time.monotonic()
        ok = bool(_ready_state["ok"])
    if not ok:
        raise AppError(503, "DEPENDENCY_UNAVAILABLE", "Database is unavailable.")
    return {"status": "ready"}
