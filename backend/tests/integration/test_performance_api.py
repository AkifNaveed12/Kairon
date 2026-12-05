"""Live integration + query-index checks for Phase 23 bulk endpoints and isolation."""

import os
from uuid import UUID

import pytest
from httpx import AsyncClient

from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(
    os.getenv("KAIRON_TEST_ENV") != "real",
    reason="Set KAIRON_TEST_ENV=real to run against live Supabase.",
)


async def test_bulk_roadmap_items_and_performance_indexes(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    user_a, user_b = users

    g_r = await api.post("/api/v1/goals", headers=user_a.headers, json={"title": "Perf Goal", "priority": "normal"})
    assert g_r.status_code == 201
    goal_id = g_r.json()["id"]

    rm_r = await api.post("/api/v1/roadmaps", headers=user_a.headers, json={"goal_id": goal_id, "title": "Track"})
    assert rm_r.status_code == 201
    rm_id = rm_r.json()["id"]

    it_r = await api.post(f"/api/v1/roadmaps/{rm_id}/items", headers=user_a.headers, json={"title": "Step 1"})
    assert it_r.status_code == 201
    item_id = UUID(it_r.json()["id"])

    bulk_a = await api.get("/api/v1/roadmaps/items", headers=user_a.headers)
    assert bulk_a.status_code == 200
    assert any(UUID(i["id"]) == item_id for i in bulk_a.json())

    # User isolation: user_b must never receive user_a's bulk items.
    bulk_b = await api.get("/api/v1/roadmaps/items", headers=user_b.headers)
    assert bulk_b.status_code == 200 and not any(UUID(i["id"]) == item_id for i in bulk_b.json())

    conn = await db_connect()
    try:
        idx = await conn.fetch(
            "select indexname from pg_indexes where schemaname='public' and indexname in "
            "('focus_sessions_user_active_idx','progress_records_user_recorded_idx',"
            "'roadmap_items_user_roadmap_idx','schedule_blocks_user_active_window_idx')"
        )
        assert len(idx) == 4
    finally:
        await conn.close()
