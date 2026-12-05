"""Live integration + RLS tests for Phase 22 analytics snapshots and dashboard."""

from datetime import UTC, date, datetime
from uuid import UUID

import pytest
from httpx import AsyncClient

from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(
    __import__("os").getenv("KAIRON_TEST_ENV") != "real",
    reason="Set KAIRON_TEST_ENV=real to run against live Supabase.",
)


async def test_dashboard_and_analytics_snapshots_isolation(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    user_a, user_b = users

    goal_r = await api.post(
        "/api/v1/goals",
        headers=user_a.headers,
        json={"title": "Analytics Goal", "priority": "high", "status": "active"},
    )
    assert goal_r.status_code == 201
    goal_id = UUID(goal_r.json()["id"])

    task_r = await api.post(
        "/api/v1/tasks",
        headers=user_a.headers,
        json={"title": "Solve Graph Problem", "goal_id": str(goal_id), "original_estimate_minutes": 60},
    )
    assert task_r.status_code == 201
    task_id = UUID(task_r.json()["id"])

    today = datetime.now(UTC).date()
    start_at = datetime.combine(today, datetime.min.time(), tzinfo=UTC)
    end_at = datetime.combine(today, datetime.min.time(), tzinfo=UTC).replace(hour=1)

    conn = await db_connect()
    try:
        run_id = await conn.fetchval(
            "insert into public.schedule_runs (user_id, window_start, window_end, input_hash, status, reason) "
            "values ($1, $2, $3, 'h1', 'completed', 'manual') returning id",
            user_a.id,
            start_at,
            end_at,
        )
        await conn.execute(
            "insert into public.schedule_blocks "
            "(user_id, schedule_run_id, task_id, title, start_at, end_at, status) "
            "values ($1, $2, $3, 'Solve Graph Problem', $4, $5, 'completed')",
            user_a.id,
            run_id,
            task_id,
            start_at,
            end_at,
        )
        await conn.execute(
            "insert into public.progress_records "
            "(user_id, task_id, goal_id, planned_minutes, actual_minutes, remaining_minutes, status, recorded_at) "
            "values ($1, $2, $3, 60, 50, 10, 'completed', $4)",
            user_a.id,
            task_id,
            goal_id,
            start_at,
        )
    finally:
        await conn.close()

    # Refresh aggregates synchronously and check dashboard + overview + cross-user isolation.
    ref_r = await api.post("/api/v1/analytics/refresh", headers=user_a.headers)
    assert ref_r.status_code == 200 and ref_r.json()["days_updated"] == 30

    ov_r = await api.get("/api/v1/analytics/overview?days=7", headers=user_a.headers)
    assert ov_r.status_code == 200
    ov = ov_r.json()
    assert ov["planned_minutes"] == 60
    assert ov["actual_minutes"] == 50
    assert ov["completed_sessions"] == 1
    assert any(g["title"] == "Analytics Goal" for g in ov["goals"])

    dash_r = await api.get(f"/api/v1/dashboard?date={date.today().isoformat()}", headers=user_a.headers)
    assert dash_r.status_code == 200
    dash = dash_r.json()
    assert dash["progress"]["actual_minutes"] == 50
    assert any(t["title"] == "Solve Graph Problem" for t in dash["next_tasks"])

    # Invalid range -> 422; user_b sees zero minutes from user_a.
    bad = await api.get("/api/v1/analytics/overview?days=365", headers=user_a.headers)
    assert bad.status_code == 422
    iso_r = await api.get("/api/v1/analytics/overview?days=7", headers=user_b.headers)
    assert iso_r.status_code == 200 and iso_r.json()["actual_minutes"] == 0 and iso_r.json()["goals"] == []
