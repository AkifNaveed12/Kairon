"""Phase 11 offline sync API tests: updated_since pull cursors, If-Match, Idempotency-Key, completion merge, RLS.

Opt in: KAIRON_TEST_ENV=real
"""

import json
from datetime import UTC, datetime, timedelta
from uuid import uuid4

import pytest
from httpx import AsyncClient

from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


async def test_offline_sync_cursors_idempotency_if_match_and_completion_merge(
    api: AsyncClient, users: tuple[TestUser, TestUser]
) -> None:
    a, b = users

    # 1. Profile version + If-Match + Idempotency-Key
    prof0 = (await api.get("/api/v1/profile", headers=a.headers)).json()
    v0 = prof0["version"]
    prefs_key = f"prof-{uuid4()}"
    p1 = await api.patch(
        "/api/v1/profile",
        headers={**a.headers, "If-Match": f'"{v0}"', "Idempotency-Key": prefs_key},
        json={"timezone": "Asia/Karachi", "preferences": {"day_mode": "minimum"}},
    )
    assert p1.status_code == 200, p1.text
    assert p1.json()["version"] == v0 + 1

    # Replay same Idempotency-Key -> same version, no double update.
    p1_replay = await api.patch(
        "/api/v1/profile",
        headers={**a.headers, "If-Match": f'"{v0}"', "Idempotency-Key": prefs_key},
        json={"timezone": "Asia/Karachi", "preferences": {"day_mode": "minimum"}},
    )
    assert p1_replay.status_code == 200
    assert p1_replay.json()["version"] == v0 + 1

    # Reusing key with different payload -> 409 IDEMPOTENCY_KEY_CONFLICT
    p_conflict = await api.patch(
        "/api/v1/profile",
        headers={**a.headers, "Idempotency-Key": prefs_key},
        json={"timezone": "UTC"},
    )
    assert p_conflict.status_code == 409
    assert p_conflict.json()["error"]["code"] == "IDEMPOTENCY_KEY_CONFLICT"

    # Stale If-Match -> 409 VERSION_CONFLICT with server_version field
    p_stale = await api.patch(
        "/api/v1/profile",
        headers={**a.headers, "If-Match": f"version-{v0}"},
        json={"display_name": "Stale"},
    )
    assert p_stale.status_code == 409
    assert p_stale.json()["error"]["code"] == "VERSION_CONFLICT"
    assert p_stale.json()["error"]["fields"]["server_version"] == str(v0 + 1)

    # 2. Idempotent task creation + If-Match patch + updated_since pull cursor
    create_key = f"task-{uuid4()}"
    t1_resp = await api.post(
        "/api/v1/tasks",
        headers={**a.headers, "Idempotency-Key": create_key},
        json={"title": "Offline sync algorithms", "original_estimate_minutes": 45, "priority": "high"},
    )
    assert t1_resp.status_code == 201, t1_resp.text
    t1 = t1_resp.json()
    t1_replay = await api.post(
        "/api/v1/tasks",
        headers={**a.headers, "Idempotency-Key": create_key},
        json={"title": "Offline sync algorithms", "original_estimate_minutes": 45, "priority": "high"},
    )
    assert t1_replay.status_code == 201
    assert t1_replay.json()["id"] == t1["id"]

    t2 = (
        await api.post(
            "/api/v1/tasks",
            headers=a.headers,
            json={"title": "Cancelled offline test", "original_estimate_minutes": 30},
        )
    ).json()
    cursor_before_edit = (await api.get("/api/v1/tasks", headers=a.headers)).json()["synced_at"]

    # Stale If-Match on task PATCH -> 409 VERSION_CONFLICT; fresh If-Match succeeds.
    assert (
        await api.patch(
            f"/api/v1/tasks/{t1['id']}",
            headers={**a.headers, "If-Match": '"99"'},
            json={"note": "bad"},
        )
    ).status_code == 409

    patched = await api.patch(
        f"/api/v1/tasks/{t1['id']}",
        headers={**a.headers, "If-Match": f'W/"{t1["version"]}"'},
        json={"note": "Updated note"},
    )
    assert patched.status_code == 200 and patched.json()["version"] == t1["version"] + 1

    # Incremental pull returns only edited task after cursor!
    delta_tasks = (
        await api.get("/api/v1/tasks", headers=a.headers, params={"updated_since": cursor_before_edit})
    ).json()
    delta_ids = [item["id"] for item in delta_tasks["items"]]
    assert t1["id"] in delta_ids and t2["id"] not in delta_ids

    # 3. Completion conflict merge (Doc 18 §24): double completion merges safely; cancelled task rejects.
    comp1 = await api.post(
        f"/api/v1/tasks/{t1['id']}/complete",
        headers={**a.headers, "Idempotency-Key": f"comp-a-{uuid4()}"},
        json={"actual_minutes": 30},
    )
    assert comp1.status_code == 200, comp1.text
    # Offline second device completes same task with different key -> merges cleanly, no 409, no double-count!
    comp2 = await api.post(
        f"/api/v1/tasks/{t1['id']}/complete",
        headers={**a.headers, "Idempotency-Key": f"comp-b-{uuid4()}"},
        json={"actual_minutes": 25},
    )
    assert comp2.status_code == 200, comp2.text
    assert comp2.json()["task"]["actual_minutes"] == 30
    assert comp2.json()["progress"]["id"] == comp1.json()["progress"]["id"]

    await api.patch(f"/api/v1/tasks/{t2['id']}", headers=a.headers, json={"status": "cancelled"})
    assert (
        await api.post(
            f"/api/v1/tasks/{t2['id']}/complete",
            headers=a.headers,
            json={"actual_minutes": 15},
        )
    ).status_code == 409

    # 4. Schedule today + updated_since cursor + block completion conflict merge
    for wd in range(1, 8):
        await api.post(
            "/api/v1/availability",
            headers=a.headers,
            json={"weekday": wd, "start_time": "08:00:00", "end_time": "22:00:00", "kind": "available"},
        )
    t3 = (
        await api.post(
            "/api/v1/tasks",
            headers=a.headers,
            json={"title": "Scheduled block merge test", "original_estimate_minutes": 45},
        )
    ).json()
    assert t3["id"]
    gen = await api.post("/api/v1/schedule/generate", headers=a.headers, json={"reason": "manual"})
    assert gen.status_code == 200, gen.text

    today_sched = (await api.get("/api/v1/schedule/today", headers=a.headers)).json()
    assert "synced_at" in today_sched and len(today_sched["items"]) >= 1
    blk = today_sched["items"][0]
    future_cursor = (datetime.now(UTC) + timedelta(minutes=5)).isoformat()
    empty_delta = (
        await api.get("/api/v1/schedule/today", headers=a.headers, params={"updated_since": future_cursor})
    ).json()
    assert empty_delta["items"] == []

    blk_comp1 = await api.post(
        f"/api/v1/schedule/blocks/{blk['id']}/complete",
        headers={**a.headers, "Idempotency-Key": f"blk1-{uuid4()}"},
        json={"actual_minutes": 30},
    )
    assert blk_comp1.status_code == 200, blk_comp1.text
    blk_comp2 = await api.post(
        f"/api/v1/schedule/blocks/{blk['id']}/complete",
        headers={**a.headers, "Idempotency-Key": f"blk2-{uuid4()}"},
        json={"actual_minutes": 30},
    )
    assert blk_comp2.status_code == 200
    assert blk_comp2.json()["schedule_updated"] is False
    assert blk_comp2.json()["progress"]["id"] == blk_comp1.json()["progress"]["id"]

    # Cross-user isolation on idempotency_records via RLS.
    conn = await db_connect()
    try:
        async with conn.transaction():
            await conn.execute("set local role authenticated")
            await conn.execute("select set_config('request.jwt.claims', $1, true)", json.dumps({"sub": str(b.id)}))
            assert await conn.fetchval("select count(*) from public.idempotency_records where user_id = $1", a.id) == 0
    finally:
        await conn.close()
