"""Phase 9 dynamic rescheduling, block execution, stale version fence & RLS tests. Opt in: KAIRON_TEST_ENV=real"""

import asyncio
import json
from datetime import UTC, datetime, timedelta
from uuid import UUID, uuid4

import pytest
from httpx import AsyncClient

from app.core.database import get_sessionmaker
from app.modules.jobs import service as jobs_service
from app.modules.rescheduling import service as rescheduling_service
from app.workers.runner import process_one
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


async def test_dynamic_rescheduling_lifecycle_conflicts_and_stale_fence(
    api: AsyncClient, users: tuple[TestUser, TestUser]
) -> None:
    a, b = users
    await api.patch("/api/v1/profile", headers=a.headers, json={"timezone": "Asia/Karachi"})

    # Evening availability 18:00–22:00 Karachi every day.
    rule_ids: list[str] = []
    for wd in range(1, 8):
        r = await api.post(
            "/api/v1/availability",
            headers=a.headers,
            json={"weekday": wd, "start_time": "18:00:00", "end_time": "22:00:00", "kind": "available"},
        )
        assert r.status_code == 201, r.text
        rule_ids.append(r.json()["id"])

    # Future week horizon starting next Monday in Karachi (UTC+5).
    now_utc = datetime.now(UTC)
    days_ahead = (7 - now_utc.weekday()) % 7 or 7
    monday_date = (now_utc + timedelta(days=days_ahead)).date()
    monday = datetime(monday_date.year, monday_date.month, monday_date.day, 0, 0, tzinfo=UTC) - timedelta(hours=5)
    week_end = monday + timedelta(days=7)

    # Create two open tasks: Task A (120m high priority -> splits 90m + 30m) and Task B (60m normal).
    (
        await api.post(
            "/api/v1/tasks",
            headers=a.headers,
            json={
                "title": "Algorithms Practice",
                "priority": "high",
                "original_estimate_minutes": 120,
                "deadline": (monday + timedelta(days=3)).isoformat(),
            },
        )
    ).raise_for_status()
    task_b = (
        await api.post(
            "/api/v1/tasks",
            headers=a.headers,
            json={
                "title": "System Design Notes",
                "priority": "normal",
                "original_estimate_minutes": 60,
                "deadline": (monday + timedelta(days=6)).isoformat(),
            },
        )
    ).json()

    gen = await api.post(
        "/api/v1/schedule/generate",
        headers={**a.headers, "Idempotency-Key": f"p9-init-{uuid4()}"},
        json={"start": monday.isoformat(), "end": week_end.isoformat(), "reason": "manual"},
    )
    assert gen.status_code == 200, gen.text
    v_after_gen = gen.json()["planning_version"]
    assert v_after_gen >= 2

    sched = (
        await api.get(
            "/api/v1/schedule",
            headers=a.headers,
            params={"start": monday.isoformat(), "end": week_end.isoformat()},
        )
    ).json()
    blocks = sched["items"]
    assert len(blocks) >= 3
    first_blk = blocks[0]
    second_blk = blocks[1]

    # 1. Stale version protection -> 409 VERSION_CONFLICT.
    stale_patch = await api.patch(
        f"/api/v1/schedule/blocks/{first_blk['id']}",
        headers=a.headers,
        json={"is_locked": True, "expected_planning_version": v_after_gen - 1},
    )
    assert stale_patch.status_code == 409
    assert stale_patch.json()["error"]["code"] == "VERSION_CONFLICT"

    # 2. Miss first block -> marks missed (history kept!), triggers future rescheduling, advances version.
    miss_res = await api.post(
        f"/api/v1/schedule/blocks/{first_blk['id']}/miss",
        headers=a.headers,
        json={"reason": "Ran late", "expected_planning_version": v_after_gen},
    )
    assert miss_res.status_code == 200, miss_res.text
    miss_json = miss_res.json()
    assert miss_json["block"]["status"] == "missed"
    assert miss_json["rescheduling"]["triggered"] is True
    assert miss_json["planning_version"] > v_after_gen

    # 3. Partial completion on next planned block (ignores unknown remaining field -> 422, computes effort server-side).
    bad_partial = await api.post(
        f"/api/v1/schedule/blocks/{second_blk['id']}/partial",
        headers=a.headers,
        json={"actual_minutes": 30, "remaining_minutes": 0},
    )
    assert bad_partial.status_code == 422

    # Refresh schedule to grab current planned block & version.
    sched2 = (
        await api.get(
            "/api/v1/schedule",
            headers=a.headers,
            params={"start": monday.isoformat(), "end": week_end.isoformat()},
        )
    ).json()
    v_now = sched2["planning_version"]
    planned_blocks = [x for x in sched2["items"] if x["status"] == "planned"]
    assert planned_blocks

    # Lock the last planned block; it must never move when a fixed event hits an earlier block.
    target_partial = planned_blocks[0]
    partial_res = await api.post(
        f"/api/v1/schedule/blocks/{target_partial['id']}/partial",
        headers=a.headers,
        json={"actual_minutes": 25, "expected_planning_version": v_now},
    )
    assert partial_res.status_code == 200, partial_res.text
    assert partial_res.json()["block"]["status"] == "partially_completed"
    v_now = partial_res.json()["planning_version"]

    # 4. Lock a planned block, then create an unexpected fixed calendar event colliding with an unlocked block.
    sched3 = (
        await api.get(
            "/api/v1/schedule",
            headers=a.headers,
            params={"start": monday.isoformat(), "end": week_end.isoformat()},
        )
    ).json()
    planned3 = [x for x in sched3["items"] if x["status"] == "planned"]
    assert len(planned3) >= 1
    protected = planned3[-1]
    locked_resp = await api.post(
        f"/api/v1/schedule/blocks/{protected['id']}/lock",
        headers=a.headers,
        json={"expected_planning_version": sched3["planning_version"]},
    )
    assert locked_resp.status_code == 200
    protected_start, protected_end = locked_resp.json()["start_at"], locked_resp.json()["end_at"]

    # Pick an unlocked planned block cleanly different from `protected` (or add task to ensure 2+ unlocked).
    extra_task = (
        await api.post(
            "/api/v1/tasks",
            headers=a.headers,
            json={"title": "Urgent Bugfix", "priority": "high", "original_estimate_minutes": 45},
        )
    ).json()
    assert extra_task["id"]

    sched4 = (
        await api.get(
            "/api/v1/schedule",
            headers=a.headers,
            params={"start": monday.isoformat(), "end": week_end.isoformat()},
        )
    ).json()
    unlocked4 = [x for x in sched4["items"] if x["status"] == "planned" and not x["is_locked"]]
    assert unlocked4
    collide_blk = unlocked4[0]

    # Unexpected fixed calendar event collides with `collide_blk`; triggers automatic calendar_changed rescheduling!
    fixed_evt = await api.post(
        "/api/v1/calendar/events",
        headers=a.headers,
        json={
            "title": "Sudden Clinic Visit",
            "start_at": collide_blk["start_at"],
            "end_at": collide_blk["end_at"],
            "timezone": "Asia/Karachi",
            "is_fixed": True,
        },
    )
    assert fixed_evt.status_code == 201, fixed_evt.text

    sched5 = (
        await api.get(
            "/api/v1/schedule",
            headers=a.headers,
            params={"start": monday.isoformat(), "end": week_end.isoformat()},
        )
    ).json()
    # Locked block never moved; no planned block overlaps the new fixed event.
    locked_after = next(x for x in sched5["items"] if x["id"] == protected["id"])
    assert locked_after["start_at"] == protected_start and locked_after["end_at"] == protected_end
    evt_s = datetime.fromisoformat(collide_blk["start_at"])
    evt_e = datetime.fromisoformat(collide_blk["end_at"])
    for blk in sched5["items"]:
        if blk["status"] == "planned":
            bs, be = datetime.fromisoformat(blk["start_at"]), datetime.fromisoformat(blk["end_at"])
            assert be <= evt_s or bs >= evt_e

    # 5. Manual move (`PATCH /schedule/blocks/{id}`): rejects fixed overlap & outside availability, succeeds cleanly.
    bad_move = await api.patch(
        f"/api/v1/schedule/blocks/{locked_after['id']}",
        headers=a.headers,
        json={"start_at": collide_blk["start_at"], "end_at": collide_blk["end_at"]},
    )
    assert bad_move.status_code == 409
    assert bad_move.json()["error"]["code"] == "SCHEDULE_CONFLICT"

    morning_start = monday + timedelta(hours=9)  # 09:00 Karachi, outside 18:00-22:00 rule
    outside_move = await api.patch(
        f"/api/v1/schedule/blocks/{locked_after['id']}",
        headers=a.headers,
        json={"start_at": morning_start.isoformat(), "end_at": (morning_start + timedelta(minutes=45)).isoformat()},
    )
    assert outside_move.status_code == 409
    assert outside_move.json()["error"]["code"] == "OUTSIDE_AVAILABILITY"

    # Valid free slot inside 18:00–22:00 on day +6 (21:00–21:45 Karachi).
    free_target = monday + timedelta(days=6, hours=21)
    good_move = await api.patch(
        f"/api/v1/schedule/blocks/{locked_after['id']}",
        headers=a.headers,
        json={
            "start_at": free_target.isoformat(),
            "end_at": (free_target + timedelta(minutes=45)).isoformat(),
            "version": locked_after["version"],
        },
    )
    assert good_move.status_code == 200, good_move.text

    # 6. Complete a block -> updates task effort + records progress + triggers schedule sync.
    sched6 = (
        await api.get(
            "/api/v1/schedule",
            headers=a.headers,
            params={"start": monday.isoformat(), "end": week_end.isoformat()},
        )
    ).json()
    comp_target = next(x for x in sched6["items"] if x["status"] == "planned")
    comp_res = await api.post(
        f"/api/v1/schedule/blocks/{comp_target['id']}/complete",
        headers=a.headers,
        json={"actual_minutes": 45, "mark_task_completed": True},
    )
    assert comp_res.status_code == 200, comp_res.text
    assert comp_res.json()["block"]["status"] == "completed"

    # 7. Idempotent explicit reschedule + changes feed.
    r_key = f"resched-{uuid4()}"
    rs1 = await api.post(
        "/api/v1/schedule/reschedule",
        headers={**a.headers, "Idempotency-Key": r_key},
        json={"start": monday.isoformat(), "end": week_end.isoformat(), "reason": "manual"},
    )
    rs2 = await api.post(
        "/api/v1/schedule/reschedule",
        headers={**a.headers, "Idempotency-Key": r_key},
        json={"start": monday.isoformat(), "end": week_end.isoformat(), "reason": "manual"},
    )
    assert rs1.status_code == 200 and rs2.status_code == 200
    assert rs1.json()["schedule_run_id"] == rs2.json()["schedule_run_id"]

    # 8. Move deadline earlier & adjust availability -> schedule changes feed stays populated & readable.
    await api.patch(
        f"/api/v1/tasks/{task_b['id']}",
        headers=a.headers,
        json={"deadline": (monday + timedelta(days=2)).isoformat()},
    )
    await api.patch(
        f"/api/v1/availability/{rule_ids[0]}",
        headers=a.headers,
        json={"end_time": "20:00:00"},
    )

    changes = (await api.get("/api/v1/schedule/changes", headers=a.headers)).json()
    actions = {c["action"] for c in changes["items"]}
    assert "missed" in actions
    assert "partially_completed" in actions
    assert "completed" in actions
    assert any(c["action"] in {"moved", "created"} for c in changes["items"])

    # 9. Worker `schedule.reschedule` job succeeds cleanly.
    async with get_sessionmaker().begin() as db:
        job = await jobs_service.enqueue(
            db,
            a.id,
            "schedule.reschedule",
            {"start": monday.isoformat(), "end": week_end.isoformat(), "reason": "system"},
        )
        job_id = job.id
    await process_one(get_sessionmaker(), "resched-worker", job_id=job_id)
    job_out = (await api.get(f"/api/v1/jobs/{job_id}", headers=a.headers)).json()
    assert job_out["status"] == "succeeded"

    # 10. Concurrent rescheduling calls serialize cleanly on profile row lock without error/overlap.
    async def _run_concurrent() -> UUID:
        async with get_sessionmaker().begin() as db:
            out = await rescheduling_service.reschedule(db, a.id, start=monday, end=week_end, reason="system")
            return out.schedule_run_id

    run_1, run_2 = await asyncio.gather(_run_concurrent(), _run_concurrent())
    assert run_1 != run_2

    # 11. Cross-user isolation -> 404 on block mutations, empty changes feed, RLS passes.
    other_changes = (await api.get("/api/v1/schedule/changes", headers=b.headers)).json()
    assert other_changes["items"] == []
    assert (
        await api.post(f"/api/v1/schedule/blocks/{comp_target['id']}/miss", headers=b.headers, json={})
    ).status_code == 404
    assert (
        await api.patch(f"/api/v1/schedule/blocks/{comp_target['id']}", headers=b.headers, json={"is_locked": True})
    ).status_code == 404

    conn = await db_connect()
    try:
        async with conn.transaction():
            await conn.execute("set local role authenticated")
            await conn.execute("select set_config('request.jwt.claims', $1, true)", json.dumps({"sub": str(b.id)}))
            for table in ("schedule_runs", "schedule_blocks", "schedule_changes"):
                assert await conn.fetchval(f"select count(*) from public.{table} where user_id = $1", a.id) == 0  # noqa: S608
    finally:
        await conn.close()
