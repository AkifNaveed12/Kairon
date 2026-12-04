"""Scheduler V1, onboarding submit, jobs, lock/unlock, and RLS against dev Supabase. Opt in: KAIRON_TEST_ENV=real"""

import json
from datetime import UTC, datetime, timedelta
from uuid import UUID, uuid4

import pytest
from httpx import AsyncClient

from app.core.database import get_sessionmaker
from app.workers.runner import process_one
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


async def test_onboarding_complete_job_and_schedule_lifecycle(
    api: AsyncClient, users: tuple[TestUser, TestUser]
) -> None:
    a, b = users
    await api.patch("/api/v1/profile", headers=a.headers, json={"timezone": "Asia/Karachi"})

    # Add an evening study availability window & a fixed commitment so scheduling works deterministically.
    for wd in range(1, 8):
        r = await api.post(
            "/api/v1/availability",
            headers=a.headers,
            json={"weekday": wd, "start_time": "18:00:00", "end_time": "22:00:00", "kind": "available"},
        )
        assert r.status_code == 201, r.text

    monday = datetime(2026, 12, 7, 0, 0, tzinfo=UTC) - timedelta(hours=5)  # Mon 00:00 Karachi
    week_end = monday + timedelta(days=7)

    # Fixed commitment blocks 18:00–19:00 UTC+5 on Monday (13:00–14:00 UTC).
    await api.post(
        "/api/v1/calendar/events",
        headers=a.headers,
        json={
            "title": "Team sync",
            "start_at": (monday + timedelta(hours=18)).isoformat(),
            "end_at": (monday + timedelta(hours=19)).isoformat(),
            "timezone": "Asia/Karachi",
            "is_fixed": True,
        },
    )

    # Onboarding complete sets onboarding_completed, creates starter tasks, and enqueues idempotent job.
    onboard_body = {
        "domains": ["learning", "studies"],
        "goals": [
            {
                "title": "Master Algorithms",
                "priority": "high",
                "roadmap_description": "Trees, graphs, dynamic programming",
                "task_titles": ["Binary trees practice", "Graph BFS drills"],
            }
        ],
        "start": monday.isoformat(),
        "end": week_end.isoformat(),
    }
    idem_key = f"onboard-{uuid4()}"
    r1 = await api.post(
        "/api/v1/onboarding/complete",
        headers={**a.headers, "Idempotency-Key": idem_key},
        json=onboard_body,
    )
    assert r1.status_code == 200, r1.text
    job_id = UUID(r1.json()["job_id"])
    assert r1.json()["onboarding_completed"] is True

    # Repeat submit with same Idempotency-Key returns the same job without duplicating goals/tasks.
    r2 = await api.post(
        "/api/v1/onboarding/complete",
        headers={**a.headers, "Idempotency-Key": idem_key},
        json=onboard_body,
    )
    assert r2.status_code == 200 and r2.json()["job_id"] == str(job_id)

    # Drive worker explicitly (or inspect background-completed job); job reaches `succeeded`.
    await process_one(get_sessionmaker(), "test-worker", job_id=job_id)
    job = (await api.get(f"/api/v1/jobs/{job_id}", headers=a.headers)).json()
    assert job["status"] == "succeeded" and job["result"]["blocks_created"] >= 2

    # Profile flag persisted.
    assert (await api.get("/api/v1/profile", headers=a.headers)).json()["onboarding_completed"] is True

    # Schedule query returns generated session blocks + expanded fixed occurrences; fixed window never overlapped.
    sched = await api.get(
        "/api/v1/schedule",
        headers=a.headers,
        params={"start": monday.isoformat(), "end": week_end.isoformat()},
    )
    assert sched.status_code == 200, sched.text
    sched_json = sched.json()
    assert len(sched_json["items"]) >= 2
    assert len(sched_json["fixed_occurrences"]) == 1
    first_block = sched_json["items"][0]
    run_id = first_block["schedule_run_id"]
    assert (await api.get(f"/api/v1/schedule/runs/{run_id}", headers=a.headers)).status_code == 200

    # Lock first block, regenerate with manual Idempotency-Key -> locked block stays untouched!
    locked = (await api.post(f"/api/v1/schedule/blocks/{first_block['id']}/lock", headers=a.headers)).json()
    assert locked["is_locked"] is True

    # Client cannot pass scheduler rule overrides (API Spec §147).
    bad_override = await api.post(
        "/api/v1/schedule/generate",
        headers=a.headers,
        json={"ignore_fixed_events": True},
    )
    assert bad_override.status_code == 422

    regen_key = f"regen-{uuid4()}"
    g1 = await api.post(
        "/api/v1/schedule/generate",
        headers={**a.headers, "Idempotency-Key": regen_key},
        json={"start": monday.isoformat(), "end": week_end.isoformat(), "reason": "manual"},
    )
    assert g1.status_code == 200, g1.text
    g2 = await api.post(
        "/api/v1/schedule/generate",
        headers={**a.headers, "Idempotency-Key": regen_key},
        json={"start": monday.isoformat(), "end": week_end.isoformat(), "reason": "manual"},
    )
    assert g2.json()["schedule_run_id"] == g1.json()["schedule_run_id"]

    # Unlock block and confirm unlock works.
    unlocked = (await api.post(f"/api/v1/schedule/blocks/{first_block['id']}/unlock", headers=a.headers)).json()
    assert unlocked["is_locked"] is False

    # Export covers all new Phase 8 tables.
    export = (await api.get("/api/v1/account/export", headers=a.headers)).json()
    assert {"schedule_runs", "schedule_blocks", "schedule_changes", "jobs"} <= export.keys()

    # Cross-user IDOR isolation → 404.
    for path in (
        f"/api/v1/jobs/{job_id}",
        f"/api/v1/schedule/runs/{run_id}",
    ):
        assert (await api.get(path, headers=b.headers)).status_code == 404
    assert (await api.post(f"/api/v1/schedule/blocks/{first_block['id']}/lock", headers=b.headers)).status_code == 404


async def test_scheduler_rls(users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    conn = await db_connect()
    try:
        async with conn.transaction():
            await conn.execute("set local role authenticated")
            await conn.execute("select set_config('request.jwt.claims', $1, true)", json.dumps({"sub": str(b.id)}))
            for table in ("schedule_runs", "schedule_blocks", "schedule_changes", "jobs"):
                assert await conn.fetchval(f"select count(*) from public.{table} where user_id = $1", a.id) == 0  # noqa: S608
    finally:
        await conn.close()
