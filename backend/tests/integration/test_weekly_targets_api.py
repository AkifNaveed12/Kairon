"""Weekly targets against the dev Supabase project. Opt in: KAIRON_TEST_ENV=real"""

import json
from datetime import UTC, date, datetime, timedelta

import pytest
from httpx import AsyncClient

from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")
URL = "/api/v1/weekly-targets"


async def test_targets_progress_weeks_and_isolation(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    await api.patch("/api/v1/profile", headers=a.headers, json={"timezone": "Asia/Karachi"})
    goal = (await api.post("/api/v1/goals", headers=a.headers, json={"title": "Ship API"})).json()
    roadmap = (await api.post("/api/v1/roadmaps", headers=a.headers, json={"goal_id": goal["id"], "title": "R"})).json()
    items = [
        (await api.post(f"/api/v1/roadmaps/{roadmap['id']}/items", headers=a.headers, json={"title": t})).json()
        for t in ("one", "two", "three")
    ]

    # Default week = this week in the user's timezone; any day normalizes to Monday.
    r = await api.post(URL, headers=a.headers, json={"goal_id": goal["id"], "metric": "items", "target_value": 3})
    assert r.status_code == 201, r.text
    target = r.json()
    this_monday = date.fromisoformat(target["week_start"])
    assert this_monday.weekday() == 0 and target["completed_value"] == 0
    wednesday = (this_monday + timedelta(days=9)).isoformat()
    nxt = (
        await api.post(
            URL, headers=a.headers, json={"goal_id": goal["id"], "week_start": wednesday, "target_value": 60}
        )
    ).json()
    assert nxt["week_start"] == (this_monday + timedelta(days=7)).isoformat()

    # Duplicate (goal, week, metric) → 409; invalid values → 422.
    dup = {"goal_id": goal["id"], "metric": "items", "target_value": 5}
    assert (await api.post(URL, headers=a.headers, json=dup)).status_code == 409
    for bad in ({"target_value": 0}, {"target_value": 5, "metric": "hours"}, {"target_value": 5, "extra": 1}):
        assert (await api.post(URL, headers=a.headers, json={"goal_id": goal["id"], **bad})).status_code == 422

    # Progress counts steps completed this week; skipped or reopened steps don't count.
    base = f"/api/v1/roadmaps/{roadmap['id']}/items"
    await api.patch(f"{base}/{items[0]['id']}", headers=a.headers, json={"status": "completed"})
    await api.patch(f"{base}/{items[1]['id']}", headers=a.headers, json={"status": "skipped"})
    t = (await api.get(f"{URL}/{target['id']}", headers=a.headers)).json()
    assert (t["completed_value"], t["progress_percent"]) == (1, 33)

    # A step completed just before Monday 00:00 Karachi time belongs to last week.
    conn = await db_connect()
    try:
        monday_local = datetime.combine(this_monday, datetime.min.time(), tzinfo=UTC) - timedelta(hours=5)
        await conn.execute(
            "update public.roadmap_items set status = 'completed', completed_at = $1 where id = $2",
            monday_local - timedelta(minutes=1),
            items[2]["id"],
        )
    finally:
        await conn.close()
    listed = (await api.get(URL, headers=a.headers, params={"week_start": this_monday.isoformat()})).json()
    assert [(x["id"], x["completed_value"]) for x in listed["items"]] == [(target["id"], 1)]

    # Update with version check.
    r = await api.patch(f"{URL}/{target['id']}", headers=a.headers, json={"target_value": 2, "version": 1})
    assert (r.json()["progress_percent"], r.json()["version"]) == (50, 2)
    r = await api.patch(f"{URL}/{target['id']}", headers=a.headers, json={"target_value": 4, "version": 1})
    assert r.status_code == 409

    # B can't read, change or target A's data.
    assert (await api.get(f"{URL}/{target['id']}", headers=b.headers)).status_code == 404
    assert (await api.patch(f"{URL}/{target['id']}", headers=b.headers, json={"target_value": 9})).status_code == 404
    r = await api.post(URL, headers=b.headers, json={"goal_id": goal["id"], "target_value": 9})
    assert r.status_code == 404
    assert (await api.get(URL, headers=b.headers)).json()["pagination"]["total"] == 0

    # Goal delete cascades its targets.
    assert (await api.delete(f"{URL}/{nxt['id']}", headers=a.headers)).status_code == 204
    await api.delete(f"/api/v1/goals/{goal['id']}", headers=a.headers)
    assert (await api.get(f"{URL}/{target['id']}", headers=a.headers)).status_code == 404


async def test_weekly_targets_rls(users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    conn = await db_connect()
    try:
        async with conn.transaction():
            await conn.execute("set local role authenticated")
            await conn.execute("select set_config('request.jwt.claims', $1, true)", json.dumps({"sub": str(b.id)}))
            assert await conn.fetchval("select count(*) from public.weekly_targets where user_id = $1", a.id) == 0
    finally:
        await conn.close()
