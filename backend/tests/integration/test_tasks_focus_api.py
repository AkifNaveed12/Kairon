"""Tasks, checklists, dependencies, focus sessions, and progress against dev Supabase. Opt in: KAIRON_TEST_ENV=real"""

import json
from uuid import uuid4

import pytest
from httpx import AsyncClient

from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


async def test_tasks_focus_progress_and_weekly_targets(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    await api.patch("/api/v1/profile", headers=a.headers, json={"timezone": "Asia/Karachi"})
    goal = (await api.post("/api/v1/goals", headers=a.headers, json={"title": "Algorithms"})).json()
    other_goal = (await api.post("/api/v1/goals", headers=a.headers, json={"title": "English"})).json()
    roadmap = (await api.post("/api/v1/roadmaps", headers=a.headers, json={"goal_id": goal["id"], "title": "R"})).json()
    step = (await api.post(f"/api/v1/roadmaps/{roadmap['id']}/items", headers=a.headers, json={"title": "BST"})).json()

    min_target = (
        await api.post(
            "/api/v1/weekly-targets",
            headers=a.headers,
            json={"goal_id": goal["id"], "metric": "minutes", "target_value": 60},
        )
    ).json()
    sess_target = (
        await api.post(
            "/api/v1/weekly-targets",
            headers=a.headers,
            json={"goal_id": goal["id"], "metric": "sessions", "target_value": 4},
        )
    ).json()

    # Cross-goal link rejected; omitted goal_id derived from roadmap step.
    bad_link = await api.post(
        "/api/v1/tasks",
        headers=a.headers,
        json={"title": "Mismatch", "goal_id": other_goal["id"], "roadmap_item_id": step["id"]},
    )
    assert bad_link.status_code == 422

    t1 = (
        await api.post(
            "/api/v1/tasks",
            headers=a.headers,
            json={
                "title": "Delete node in BST",
                "roadmap_item_id": step["id"],
                "original_estimate_minutes": 45,
                "priority": "high",
            },
        )
    ).json()
    assert (t1["goal_id"], t1["remaining_minutes"], t1["actual_minutes"]) == (goal["id"], 45, 0)

    t2 = (
        await api.post(
            "/api/v1/tasks",
            headers=a.headers,
            json={"title": "AVL rotations", "goal_id": goal["id"], "original_estimate_minutes": 30},
        )
    ).json()

    # Checklist CRUD & ordering.
    c1 = (await api.post(f"/api/v1/tasks/{t1['id']}/checklist", headers=a.headers, json={"title": "Leaf case"})).json()
    c0 = (
        await api.post(
            f"/api/v1/tasks/{t1['id']}/checklist",
            headers=a.headers,
            json={"title": "Setup tree fixture", "position": 0},
        )
    ).json()
    assert c0["position"] == 0
    r = await api.patch(f"/api/v1/tasks/{t1['id']}/checklist/{c1['id']}", headers=a.headers, json={"completed": True})
    assert r.status_code == 200 and r.json()["completed"] is True
    assert (await api.delete(f"/api/v1/tasks/{t1['id']}/checklist/{c0['id']}", headers=a.headers)).status_code == 204
    assert [i["title"] for i in (await api.get(f"/api/v1/tasks/{t1['id']}/checklist", headers=a.headers)).json()] == [
        "Leaf case"
    ]

    # Dependencies + cycle rejection.
    dep = await api.post(
        f"/api/v1/tasks/{t2['id']}/dependencies", headers=a.headers, json={"depends_on_task_id": t1["id"]}
    )
    assert dep.status_code == 201
    assert (
        await api.post(
            f"/api/v1/tasks/{t2['id']}/dependencies", headers=a.headers, json={"depends_on_task_id": t1["id"]}
        )
    ).status_code == 409
    cycle = await api.post(
        f"/api/v1/tasks/{t1['id']}/dependencies", headers=a.headers, json={"depends_on_task_id": t2["id"]}
    )
    assert cycle.status_code == 409 and cycle.json()["error"]["code"] == "DEPENDENCY_CYCLE"
    assert (
        await api.delete(f"/api/v1/tasks/{t2['id']}/dependencies/{dep.json()['id']}", headers=a.headers)
    ).status_code == 204

    # Optimistic version conflict on PATCH.
    patched = await api.patch(
        f"/api/v1/tasks/{t1['id']}", headers=a.headers, json={"note": "Check root null", "version": 1}
    )
    assert patched.status_code == 200 and patched.json()["version"] == 2
    stale = await api.patch(f"/api/v1/tasks/{t1['id']}", headers=a.headers, json={"note": "Stale", "version": 1})
    assert stale.status_code == 409 and stale.json()["error"]["code"] == "VERSION_CONFLICT"

    # Focus session lifecycle: start → pause → resume → finish + double-finish idempotency.
    s = (await api.post("/api/v1/focus-sessions", headers=a.headers, json={"task_id": t1["id"]})).json()
    assert s["status"] == "active" and s["planned_minutes"] == 45
    assert (await api.post(f"/api/v1/focus-sessions/{s['id']}/pause", headers=a.headers)).json()["status"] == "paused"
    assert (await api.post(f"/api/v1/focus-sessions/{s['id']}/resume", headers=a.headers)).json()["status"] == "active"

    finish_body = {"actual_minutes": 25, "note": "Two-child case left"}
    f1 = await api.post(f"/api/v1/focus-sessions/{s['id']}/finish", headers=a.headers, json=finish_body)
    assert f1.status_code == 200, f1.text
    f1_json = f1.json()
    assert f1_json["task"]["remaining_minutes"] == 20
    assert f1_json["task"]["original_estimate_minutes"] == 45
    assert f1_json["task"]["actual_minutes"] == 25
    assert f1_json["progress"]["status"] == "partial"

    # Second finish is idempotent (same progress record, effort not double-counted).
    f2 = (await api.post(f"/api/v1/focus-sessions/{s['id']}/finish", headers=a.headers, json=finish_body)).json()
    assert f2["progress"]["id"] == f1_json["progress"]["id"]
    assert f2["task"]["actual_minutes"] == 25

    # Complete task 2 directly via POST /complete -> adds another progress record.
    comp = (await api.post(f"/api/v1/tasks/{t2['id']}/complete", headers=a.headers, json={"actual_minutes": 20})).json()
    assert (comp["task"]["status"], comp["task"]["remaining_minutes"]) == ("completed", 0)

    # Weekly targets now compute real minutes (25 + 20 = 45) and sessions (2) for the week!
    mt = (await api.get(f"/api/v1/weekly-targets/{min_target['id']}", headers=a.headers)).json()
    st = (await api.get(f"/api/v1/weekly-targets/{sess_target['id']}", headers=a.headers)).json()
    assert (mt["completed_value"], mt["progress_percent"]) == (45, 75)
    assert (st["completed_value"], st["progress_percent"]) == (2, 50)

    # Progress summary, task progress, activity pagination, and export coverage.
    summary = (await api.get("/api/v1/progress/summary", headers=a.headers, params={"goal_id": goal["id"]})).json()
    assert (summary["actual_minutes"], summary["tasks_completed"]) == (45, 1)
    assert (await api.get(f"/api/v1/tasks/{t1['id']}/progress", headers=a.headers)).json()["pagination"]["total"] == 1
    act = (await api.get("/api/v1/activity", headers=a.headers, params={"page": 1, "limit": 2})).json()
    assert len(act["items"]) == 2 and act["pagination"]["has_next"] is True

    export = (await api.get("/api/v1/account/export", headers=a.headers)).json()
    assert {
        "tasks",
        "task_dependencies",
        "task_checklist_items",
        "focus_sessions",
        "progress_records",
        "activity_records",
    } <= export.keys()

    # Isolation (IDOR → 404).
    for method, path in (
        ("get", f"/api/v1/tasks/{t1['id']}"),
        ("patch", f"/api/v1/tasks/{t1['id']}"),
        ("delete", f"/api/v1/tasks/{t1['id']}"),
        ("get", f"/api/v1/tasks/{t1['id']}/checklist"),
        ("get", f"/api/v1/focus-sessions/{s['id']}"),
        ("post", f"/api/v1/focus-sessions/{s['id']}/pause"),
    ):
        resp = await getattr(api, method)(path, headers=b.headers, **({"json": {}} if method == "patch" else {}))
        assert resp.status_code == 404
    assert (await api.post("/api/v1/focus-sessions", headers=b.headers, json={"task_id": t1["id"]})).status_code == 404
    assert (await api.get(f"/api/v1/tasks/{uuid4()}", headers=a.headers)).status_code == 404

    # Deleting task preserves historical progress while removing the task.
    assert (await api.delete(f"/api/v1/tasks/{t1['id']}", headers=a.headers)).status_code == 204
    assert (await api.get(f"/api/v1/weekly-targets/{min_target['id']}", headers=a.headers)).json()[
        "completed_value"
    ] == 45


async def test_tasks_focus_rls(users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    conn = await db_connect()
    try:
        async with conn.transaction():
            await conn.execute("set local role authenticated")
            await conn.execute("select set_config('request.jwt.claims', $1, true)", json.dumps({"sub": str(b.id)}))
            for table in (
                "tasks",
                "task_dependencies",
                "task_checklist_items",
                "focus_sessions",
                "progress_records",
                "activity_records",
            ):
                assert await conn.fetchval(f"select count(*) from public.{table} where user_id = $1", a.id) == 0  # noqa: S608
    finally:
        await conn.close()
