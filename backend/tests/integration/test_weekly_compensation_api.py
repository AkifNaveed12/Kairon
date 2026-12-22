"""Weekly hours per goal through the real API + DB: planned, compensated after a miss, reduced by real work.

Opt in: KAIRON_TEST_ENV=real
"""

from datetime import UTC, datetime, time
from zoneinfo import ZoneInfo

import pytest
from httpx import AsyncClient

from app.modules.weekly_targets.domain import current_week, week_bounds
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")

TZ = ZoneInfo("Asia/Karachi")


async def _week_sessions(api: AsyncClient, user: TestUser, goal_task_ids: set[str]) -> list[dict[str, object]]:
    now = datetime.now(UTC)
    _, week_end = week_bounds(current_week(TZ, now), TZ)
    res = await api.get(
        "/api/v1/schedule",
        params={"start": now.isoformat(), "end": week_end.isoformat()},
        headers=user.headers,
    )
    assert res.status_code == 200, res.text
    return [b for b in res.json()["items"] if b.get("task_id") in goal_task_ids and b["status"] == "planned"]


def _minutes(blocks: list[dict[str, object]]) -> int:
    return sum(
        int((datetime.fromisoformat(str(b["end_at"])) - datetime.fromisoformat(str(b["start_at"]))).total_seconds())
        // 60
        for b in blocks
    )


async def _goal_task_ids(api: AsyncClient, user: TestUser, goal_id: str) -> set[str]:
    res = await api.get("/api/v1/tasks", params={"goal_id": goal_id, "limit": 100}, headers=user.headers)
    assert res.status_code == 200, res.text
    return {t["id"] for t in res.json()["items"]}


async def test_weekly_hours_are_planned_compensated_and_reduced(
    api: AsyncClient, users: tuple[TestUser, TestUser]
) -> None:
    a, _ = users
    now_local = datetime.now(TZ)
    if now_local.weekday() == 6 and now_local.time() > time(18, 0):
        pytest.skip("too little of the week left to plan 2 h meaningfully")
    prefs = {"sleep_start": "01:00", "sleep_end": "07:30", "max_sleep_delay_minutes": 60, "latest_work_time": "23:00"}
    res = await api.patch("/api/v1/profile", json={"timezone": TZ.key, "preferences": prefs}, headers=a.headers)
    assert res.status_code == 200, res.text
    assert res.json()["preferences"]["max_sleep_delay_minutes"] == 60

    goal = await api.post(
        "/api/v1/goals", json={"title": "Learn FastAPI", "weekly_target_minutes": 120}, headers=a.headers
    )
    assert goal.status_code == 201, goal.text
    assert goal.json()["weekly_target_minutes"] == 120
    goal_id = goal.json()["id"]
    bad = await api.post("/api/v1/goals", json={"title": "x", "weekly_target_minutes": 5}, headers=a.headers)
    assert bad.status_code == 422

    assert (await api.post("/api/v1/schedule/generate", json={}, headers=a.headers)).status_code == 200
    task_ids = await _goal_task_ids(api, a, goal_id)
    assert task_ids, "a goal with weekly hours gets a practice task automatically"
    planned = await _week_sessions(api, a, task_ids)
    assert _minutes(planned) == 120

    # Missing a session doesn't shrink the week: its time is replanned elsewhere in the same week.
    first = planned[0]
    miss = await api.post(f"/api/v1/schedule/blocks/{first['id']}/miss", json={}, headers=a.headers)
    assert miss.status_code == 200, miss.text
    assert _minutes(await _week_sessions(api, a, task_ids)) == 120

    # Real work counts: completing 30 minutes leaves 90 to plan this week.
    nxt = (await _week_sessions(api, a, task_ids))[0]
    done = await api.post(
        f"/api/v1/schedule/blocks/{nxt['id']}/complete", json={"actual_minutes": 30}, headers=a.headers
    )
    assert done.status_code == 200, done.text
    assert _minutes(await _week_sessions(api, a, task_ids)) == 90

    # Clearing the weekly target returns the goal to normal task-based planning.
    goal_now = (await api.get(f"/api/v1/goals/{goal_id}", headers=a.headers)).json()
    upd = await api.patch(
        f"/api/v1/goals/{goal_id}",
        json={"weekly_target_minutes": None, "version": goal_now["version"]},
        headers=a.headers,
    )
    assert upd.status_code == 200 and upd.json()["weekly_target_minutes"] is None
