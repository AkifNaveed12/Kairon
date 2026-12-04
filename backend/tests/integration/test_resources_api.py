"""Resources against the dev Supabase project. Opt in: KAIRON_TEST_ENV=real"""

import json

import pytest
from httpx import AsyncClient

from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


async def test_resources_links_filters_isolation(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    goal = (await api.post("/api/v1/goals", headers=a.headers, json={"title": "Learn Go"})).json()
    roadmap = (
        await api.post("/api/v1/roadmaps", headers=a.headers, json={"goal_id": goal["id"], "title": "Go"})
    ).json()
    item = (await api.post(f"/api/v1/roadmaps/{roadmap['id']}/items", headers=a.headers, json={"title": "Tour"})).json()

    r = await api.post(
        "/api/v1/resources",
        headers=a.headers,
        json={"url": "https://Go.dev/tour", "type": "docs", "goal_ids": [goal["id"]], "roadmap_item_ids": [item["id"]]},
    )
    assert r.status_code == 201, r.text
    res = r.json()
    assert (res["title"], res["provider"], res["url"]) == ("go.dev", "go.dev", "https://go.dev/tour")
    assert res["goal_ids"] == [goal["id"]] and res["roadmap_item_ids"] == [item["id"]]
    book = (
        await api.post("/api/v1/resources", headers=a.headers, json={"title": "The Go book", "type": "book"})
    ).json()

    by_goal = (await api.get("/api/v1/resources", headers=a.headers, params={"goal_id": goal["id"]})).json()
    assert [x["id"] for x in by_goal["items"]] == [res["id"]]
    books = (await api.get("/api/v1/resources", headers=a.headers, params={"type": "book"})).json()
    assert [x["id"] for x in books["items"]] == [book["id"]]

    for bad in ("javascript:alert(1)", "file:///etc/passwd", "intent://x#Intent;end"):
        assert (await api.post("/api/v1/resources", headers=a.headers, json={"url": bad})).status_code == 422
    assert (await api.post("/api/v1/resources", headers=a.headers, json={"type": "book"})).status_code == 422
    xss = (await api.post("/api/v1/resources", headers=a.headers, json={"title": "<script>alert(1)</script>"})).json()
    assert xss["title"] == "<script>alert(1)</script>"  # stored as text; the app renders it as text

    r = await api.patch(f"/api/v1/resources/{res['id']}", headers=a.headers, json={"url": "https://www.youtube.com/x"})
    assert r.json()["provider"] == "youtube.com"
    r = await api.put(f"/api/v1/resources/{res['id']}/links", headers=a.headers, json={"goal_ids": []})
    assert r.json()["goal_ids"] == [] and r.json()["roadmap_item_ids"] == []

    # B can't see A's resources or link its own resource to A's goal.
    assert (await api.get(f"/api/v1/resources/{res['id']}", headers=b.headers)).status_code == 404
    mine = (await api.post("/api/v1/resources", headers=b.headers, json={"title": "B's"})).json()
    r = await api.put(f"/api/v1/resources/{mine['id']}/links", headers=b.headers, json={"goal_ids": [goal["id"]]})
    assert r.status_code == 422
    assert (await api.get("/api/v1/resources", headers=b.headers)).json()["pagination"]["total"] == 1

    # Deleting the goal drops its links, not the resource.
    await api.put(f"/api/v1/resources/{res['id']}/links", headers=a.headers, json={"goal_ids": [goal["id"]]})
    await api.delete(f"/api/v1/goals/{goal['id']}", headers=a.headers)
    assert (await api.get(f"/api/v1/resources/{res['id']}", headers=a.headers)).json()["goal_ids"] == []
    assert (await api.delete(f"/api/v1/resources/{res['id']}", headers=a.headers)).status_code == 204


async def test_resources_rls(users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    conn = await db_connect()
    try:
        async with conn.transaction():
            await conn.execute("set local role authenticated")
            await conn.execute("select set_config('request.jwt.claims', $1, true)", json.dumps({"sub": str(b.id)}))
            for table in ("resources", "resource_links"):
                assert await conn.fetchval(f"select count(*) from public.{table} where user_id = $1", a.id) == 0  # noqa: S608
            with pytest.raises(Exception, match="check constraint|violates"):
                await conn.execute(
                    "insert into public.resources (user_id, title, type, url) values ($1, 'x', 'docs', 'javascript:x')",
                    b.id,
                )
    finally:
        await conn.close()
