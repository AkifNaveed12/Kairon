"""Live integration + RLS tests for Phase 21 personalization."""

from datetime import UTC, datetime, timedelta
from uuid import UUID

import pytest
from httpx import AsyncClient

from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(
    __import__("os").getenv("KAIRON_TEST_ENV") != "real",
    reason="Set KAIRON_TEST_ENV=real to run against live Supabase.",
)


async def test_personalization_lifecycle_and_rls(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    user_a, user_b = users

    # 1. Fresh user starts enabled with empty signals and zero proposals.
    r0 = await api.get("/api/v1/personalization", headers=user_a.headers)
    assert r0.status_code == 200 and r0.json()["enabled"] is True and r0.json()["proposals"] == []

    # 2. Seed 6 completed 30m evening progress rows directly on Postgres for user_a.
    task_r = await api.post(
        "/api/v1/tasks",
        headers=user_a.headers,
        json={"title": "Personalization Task", "original_estimate_minutes": 60, "priority": "normal"},
    )
    assert task_r.status_code == 201
    task_id = UUID(task_r.json()["id"])

    conn = await db_connect()
    try:
        base_dt = datetime(2026, 12, 4, 18, 0, tzinfo=UTC)
        for i in range(6):
            await conn.execute(
                """
                insert into public.progress_records
                  (user_id, task_id, planned_minutes, actual_minutes, remaining_minutes, status, recorded_at)
                values ($1, $2, 60, 30, 0, 'completed', $3)
                """,
                user_a.id,
                task_id,
                base_dt - timedelta(days=i),
            )
    finally:
        await conn.close()

    # 3. Recompute signals & verify explainable proposal generated.
    rec = await api.post("/api/v1/personalization/recompute", headers=user_a.headers)
    assert rec.status_code == 200
    body = rec.json()
    assert body["sample_count"] == 6
    assert body["preferred_window"] == "evening"
    assert len(body["signals"]) >= 3
    session_prop = next(p for p in body["proposals"] if p["category"] == "session_length")
    prop_id = session_prop["id"]

    # 4. Cross-user isolation: user_b cannot accept user_a's proposal -> 404.
    cross = await api.post(f"/api/v1/personalization/proposals/{prop_id}/accept", headers=user_b.headers)
    assert cross.status_code == 404

    # 5. Accept updates profile.preferences cleanly.
    acc = await api.post(f"/api/v1/personalization/proposals/{prop_id}/accept", headers=user_a.headers)
    assert acc.status_code == 200 and acc.json()["applied_to_preferences"] is True
    prof = await api.get("/api/v1/profile", headers=user_a.headers)
    assert prof.status_code == 200
    assert prof.json()["preferences"]["preferred_session_minutes"] == 30

    # 6. Toggle off stops further proposals & personalization bias.
    off = await api.patch("/api/v1/personalization/settings", headers=user_a.headers, json={"enabled": False})
    assert off.status_code == 200 and off.json()["enabled"] is False
    await api.patch("/api/v1/personalization/settings", headers=user_a.headers, json={"enabled": True})
