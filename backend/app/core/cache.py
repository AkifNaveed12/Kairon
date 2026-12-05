"""Bounded, strictly user-scoped in-process TTL cache for immutable/expensive read DTOs."""

import time
from dataclasses import dataclass
from typing import Any
from uuid import UUID


@dataclass
class _Entry:
    value: Any
    expires_at: float


class UserScopedCache:
    """In-memory cache whose keys always start with `(user_id, namespace, key)` — never crosses users."""

    def __init__(self, *, max_entries: int = 2000, default_ttl_seconds: float = 45.0) -> None:
        self._max_entries = max_entries
        self._default_ttl = default_ttl_seconds
        self._store: dict[tuple[UUID, str, str], _Entry] = {}

    def get(self, user_id: UUID, namespace: str, key: str) -> Any | None:
        full_key = (user_id, namespace, key)
        entry = self._store.get(full_key)
        if entry is None:
            return None
        if entry.expires_at <= time.monotonic():
            self._store.pop(full_key, None)
            return None
        return entry.value

    def set(self, user_id: UUID, namespace: str, key: str, value: Any, *, ttl_seconds: float | None = None) -> None:
        now = time.monotonic()
        if len(self._store) >= self._max_entries:
            expired = [k for k, v in self._store.items() if v.expires_at <= now]
            for k in expired:
                self._store.pop(k, None)
            while len(self._store) >= self._max_entries:
                oldest = next(iter(self._store))
                self._store.pop(oldest, None)
        ttl = self._default_ttl if ttl_seconds is None else ttl_seconds
        self._store[(user_id, namespace, key)] = _Entry(value=value, expires_at=now + ttl)

    def invalidate_user(self, user_id: UUID, namespace: str | None = None) -> int:
        keys = [k for k in self._store if k[0] == user_id and (namespace is None or k[1] == namespace)]
        for k in keys:
            self._store.pop(k, None)
        return len(keys)

    def clear(self) -> None:
        self._store.clear()


app_cache = UserScopedCache()
