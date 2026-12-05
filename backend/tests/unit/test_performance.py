"""Unit tests & latency benchmark for Phase 23 user-scoped cache and scheduler engine."""

import time
from datetime import datetime, timedelta
from uuid import uuid4
from zoneinfo import ZoneInfo

from app.core.cache import UserScopedCache
from app.modules.availability.domain import Rule, free_windows
from app.modules.scheduling.engine.allocator import schedule
from app.modules.scheduling.engine.types import PlanningContext, TaskCandidate


def test_user_scoped_cache_isolation_eviction_and_invalidation() -> None:
    cache = UserScopedCache(max_entries=3, default_ttl_seconds=60.0)
    u1, u2 = uuid4(), uuid4()

    cache.set(u1, "analytics_overview", "7", {"actual": 120})
    cache.set(u2, "analytics_overview", "7", {"actual": 999})

    assert cache.get(u1, "analytics_overview", "7") == {"actual": 120}
    assert cache.get(u2, "analytics_overview", "7") == {"actual": 999}

    # Invalidation for u1 preserves u2.
    cache.invalidate_user(u1, "analytics_overview")
    assert cache.get(u1, "analytics_overview", "7") is None
    assert cache.get(u2, "analytics_overview", "7") == {"actual": 999}

    # TTL expiration drops stale items.
    cache.set(u1, "ns", "short", "v", ttl_seconds=0.01)
    time.sleep(0.02)
    assert cache.get(u1, "ns", "short") is None

    # Bounded eviction caps store size cleanly at max_entries=3.
    for i in range(6):
        cache.set(u1, "ns", f"k{i}", i)
    assert sum(1 for i in range(6) if cache.get(u1, "ns", f"k{i}") is not None) <= 3


def test_scheduler_100_tasks_benchmark_under_250ms() -> None:
    tz = ZoneInfo("UTC")
    now = datetime(2026, 12, 7, 8, 0, tzinfo=tz)
    rules = [Rule(d, now.time(), (now + timedelta(hours=12)).time(), "available") for d in range(1, 8)]
    windows = free_windows(rules, [], tz, now.date(), now.date() + timedelta(days=13))
    tasks = [TaskCandidate(uuid4(), f"Task {i}", None, None, ("high", "normal", "low")[i % 3], 60) for i in range(100)]
    ctx = PlanningContext(uuid4(), tz, now, now + timedelta(days=14), now, windows, [], [], tasks)

    t0 = time.perf_counter()
    out = schedule(ctx)
    elapsed_ms = (time.perf_counter() - t0) * 1000.0
    assert len(out.placements) == 100
    assert elapsed_ms < 250.0
