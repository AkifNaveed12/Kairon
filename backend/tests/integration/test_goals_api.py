"""Goals against the dev Supabase project. Opt in: KAIRON_TEST_ENV=real"""

import json

import pytest
from httpx import AsyncClient

from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


async def test_goal_lifecycle_filters_and_isolation(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    body = {"title": "Learn Rust", "category": "learning", "target_date": "2027-03-01", "priority": "high"}
    r = await api.post("/api/v1/goals", headers=a.headers, json=body)
    assert r.status_code == 201, r.text
    goal = r.json()
    assert goal["status"] == "active" and goal["version"] == 1
    planned = (
        await api.post("/api/v1/goals", headers=a.headers, json={"title": "Run 10k", "status": "planned"})
    ).json()
    url = f"/api/v1/goals/{goal['id']}"

    r = await api.patch(url, headers=a.headers, json={"status": "completed"})
    assert r.status_code == 200 and r.json()["completed_at"] is not None
    r = await api.patch(url, headers=a.headers, json={"status": "paused"})
    assert r.status_code == 409 and r.json()["error"]["code"] == "INVALID_STATUS_TRANSITION"
    r = await api.patch(url, headers=a.headers, json={"status": "active", "version": 2})
    assert r.status_code == 200 and r.json()["completed_at"] is None and r.json()["version"] == 3
    assert (await api.patch(url, headers=a.headers, json={"title": "x", "version": 1})).status_code == 409

    assert (await api.patch(url, headers=a.headers, json={"status": "archived"})).status_code == 200
    visible = (await api.get("/api/v1/goals", headers=a.headers)).json()
    assert [g["id"] for g in visible["items"]] == [planned["id"]]  # archived hidden by default
    archived = (await api.get("/api/v1/goals", headers=a.headers, params={"status": "archived"})).json()
    assert [g["id"] for g in archived["items"]] == [goal["id"]]
    both = await api.get("/api/v1/goals", headers=a.headers, params=[("status", "archived"), ("status", "planned")])
    assert both.json()["pagination"]["total"] == 2

    assert (await api.get(url, headers=b.headers)).status_code == 404
    assert (await api.patch(url, headers=b.headers, json={"title": "mine"})).status_code == 404
    assert (await api.get("/api/v1/goals", headers=b.headers)).json()["pagination"]["total"] == 0
    assert (await api.delete(url, headers=a.headers)).status_code == 204
    assert (await api.get(url, headers=a.headers)).status_code == 404


async def test_goal_rls(users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    conn = await db_connect()
    try:
        async with conn.transaction():
            await conn.execute("set local role authenticated")
            await conn.execute("select set_config('request.jwt.claims', $1, true)", json.dumps({"sub": str(b.id)}))
            assert await conn.fetchval("select count(*) from public.goals where user_id = $1", a.id) == 0
            assert await conn.execute("update public.goals set title = 'x' where user_id = $1", a.id) == "UPDATE 0"
    finally:
        await conn.close()
