"""Roadmaps + items against the dev Supabase project. Opt in: KAIRON_TEST_ENV=real"""

import json
from typing import Any

import pytest
from httpx import AsyncClient

from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


async def _roadmap(api: AsyncClient, user: TestUser) -> dict[str, Any]:
    goal = (await api.post("/api/v1/goals", headers=user.headers, json={"title": "Learn ML"})).json()
    r = await api.post(
        "/api/v1/roadmaps", headers=user.headers, json={"goal_id": goal["id"], "title": "ML path", "description": "x"}
    )
    assert r.status_code == 201, r.text
    return dict(r.json())


async def test_items_order_nesting_progress(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    roadmap = await _roadmap(api, a)
    base = f"/api/v1/roadmaps/{roadmap['id']}/items"
    ids = []
    for title in ("Python", "NumPy", "Pandas"):
        r = await api.post(base, headers=a.headers, json={"title": title, "estimated_minutes": 120})
        assert r.status_code == 201, r.text
        ids.append(r.json()["id"])
    first = await api.post(base, headers=a.headers, json={"title": "Setup", "position": 0})
    items = (await api.get(base, headers=a.headers)).json()
    assert [i["title"] for i in items] == ["Setup", "Python", "NumPy", "Pandas"]
    assert [i["position"] for i in items] == [0, 1, 2, 3]

    # Reverse via reorder (swaps need the deferred unique constraint), then move one to the end.
    order = [i["id"] for i in reversed(items)]
    r = await api.post(f"{base}/reorder", headers=a.headers, json={"item_ids": order})
    assert r.status_code == 200, r.text
    assert [i["title"] for i in r.json()] == ["Pandas", "NumPy", "Python", "Setup"]
    r = await api.post(f"{base}/reorder", headers=a.headers, json={"item_ids": order[:2]})
    assert r.status_code == 422

    # Nesting: NumPy under Python; Python can't then go under NumPy.
    r = await api.patch(f"{base}/{ids[1]}", headers=a.headers, json={"parent_item_id": ids[0]})
    assert r.status_code == 200 and r.json()["position"] == 0
    r = await api.patch(f"{base}/{ids[0]}", headers=a.headers, json={"parent_item_id": ids[1]})
    assert r.status_code == 422
    top = [i for i in (await api.get(base, headers=a.headers)).json() if i["parent_item_id"] is None]
    assert [i["position"] for i in top] == [0, 1, 2]  # gap closed

    # Prerequisites: Pandas needs Python; Python needing Pandas would be a cycle.
    r = await api.put(f"{base}/{ids[2]}/prerequisites", headers=a.headers, json={"prerequisite_ids": [ids[0]]})
    assert r.status_code == 200 and r.json()["prerequisite_ids"] == [ids[0]]
    r = await api.put(f"{base}/{ids[0]}/prerequisites", headers=a.headers, json={"prerequisite_ids": [ids[2]]})
    assert r.status_code == 409 and r.json()["error"]["code"] == "DEPENDENCY_CYCLE"

    # Progress is derived: 1 completed, 1 skipped out of 4 → 1/3.
    await api.patch(f"{base}/{ids[0]}", headers=a.headers, json={"status": "completed"})
    await api.patch(f"{base}/{first.json()['id']}", headers=a.headers, json={"status": "skipped"})
    summary = (await api.get(f"/api/v1/roadmaps/{roadmap['id']}", headers=a.headers)).json()
    assert (summary["items_count"], summary["completed_count"], summary["progress_percent"]) == (4, 1, 33)

    # Deleting Python removes NumPy (its child) too.
    assert (await api.delete(f"{base}/{ids[0]}", headers=a.headers)).status_code == 204
    assert [i["title"] for i in (await api.get(base, headers=a.headers)).json()] == ["Pandas", "Setup"]

    # Isolation: B can't read, add to, or attach A's goal.
    assert (await api.get(base, headers=b.headers)).status_code == 404
    assert (await api.post(base, headers=b.headers, json={"title": "x"})).status_code == 404
    r = await api.post("/api/v1/roadmaps", headers=b.headers, json={"goal_id": roadmap["goal_id"], "title": "x"})
    assert r.status_code == 404


async def test_malicious_nesting_and_sizes(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, _ = users
    base = f"/api/v1/roadmaps/{(await _roadmap(api, a))['id']}/items"
    parent = None
    for level in range(5):
        r = await api.post(base, headers=a.headers, json={"title": f"L{level}", "parent_item_id": parent})
        assert r.status_code == 201
        parent = r.json()["id"]
    r = await api.post(base, headers=a.headers, json={"title": "too deep", "parent_item_id": parent})
    assert r.status_code == 422
    assert (await api.post(base, headers=a.headers, json={"title": "x", "estimated_minutes": 0})).status_code == 422
    assert (await api.post(base, headers=a.headers, json={"title": "x" * 201})).status_code == 422


async def test_roadmap_rls(users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    conn = await db_connect()
    try:
        async with conn.transaction():
            await conn.execute("set local role authenticated")
            await conn.execute("select set_config('request.jwt.claims', $1, true)", json.dumps({"sub": str(b.id)}))
            for table in ("roadmaps", "roadmap_items", "roadmap_item_prerequisites"):
                assert await conn.fetchval(f"select count(*) from public.{table} where user_id = $1", a.id) == 0  # noqa: S608
    finally:
        await conn.close()
