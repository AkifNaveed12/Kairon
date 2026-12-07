import math
import time
from collections.abc import Awaitable, Callable

from fastapi import Depends

from app.core.auth import CurrentUser, current_user
from app.core.config import get_settings
from app.core.errors import AppError

# shortcut: per-process fixed window. Each of WEB_CONCURRENCY workers enforces its share of the limit, so the
# total stays as configured; move to Redis once traffic is spread over several machines (B8).
_hits: dict[tuple[str, str, int], int] = {}


def check_rate(category: str, key: str, now: float | None = None) -> None:
    settings = get_settings()
    window = settings.rate_limit_window_seconds
    now = time.time() if now is None else now
    bucket = int(now // window)
    if len(_hits) > 50_000:  # drop old windows so memory stays bounded
        for k in [k for k in _hits if k[2] < bucket]:
            del _hits[k]
    count = _hits.get((category, key, bucket), 0) + 1
    _hits[(category, key, bucket)] = count
    if count > math.ceil(settings.rate_limits[category] / max(1, settings.web_concurrency)):
        retry = max(1, math.ceil((bucket + 1) * window - now))
        headers = {"Retry-After": str(retry)}
        raise AppError(429, "RATE_LIMITED", "Too many requests. Try again shortly.", headers=headers)


def limited(category: str) -> Callable[..., Awaitable[CurrentUser]]:
    """Authenticated + rate-limited per user (key = JWT sub). Use as `user = Depends(limited("writes"))`."""

    async def dependency(user: CurrentUser = Depends(current_user)) -> CurrentUser:
        check_rate(category, str(user.id))
        return user

    return dependency
