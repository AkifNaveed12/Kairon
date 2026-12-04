"""Phase 10 planning preferences validation, scheduler integration & RLS tests. Opt in: KAIRON_TEST_ENV=real"""

import json
from datetime import UTC, datetime, timedelta
from uuid import uuid4

import pytest
from httpx import AsyncClient

from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


async def test_planning_preferences_lifecycle_and_scheduler_behavior(
    api: AsyncClient, users: tuple[TestUser, TestUser]
) -> None:
    a, b = users

    # 1. Fresh profile hydrates default planning preferences cleanly.
    prof = (await api.get("/api/v1/profile", headers=a.headers)).json()
    assert prof["preferences"]["day_mode"] == "normal"
    assert prof["preferences"]["active_day_budget_minutes"] == 180
    assert prof["preferences"]["sleep_start"] == "23:00"

    # 2. Conflicting/impossible settings fail with 422 VALIDATION_ERROR.
    for bad_prefs in (
        {"minimum_day_minutes": 240, "normal_day_minutes": 180},
        {"normal_day_minutes": 400, "deep_work_day_minutes": 300},
        {"sleep_start": "23:00", "sleep_end": "23:00"},
        {"sleep_start": "02:00", "sleep_end": "04:00"},
        {"sleep_start": "22:00", "sleep_end": "06:00", "latest_work_time": "23:30"},
        {"unknown_weight": 99},
    ):
        r = await api.patch("/api/v1/profile", headers=a.headers, json={"preferences": bad_prefs})
        assert r.status_code == 422, f"Expected 422 for {bad_prefs}, got {r.status_code}"

    # 3. Valid preference update persists and drives chunk sizing, sleep protection & day pacing.
    await api.patch("/api/v1/profile", headers=a.headers, json={"timezone": "Asia/Karachi"})
    upd = await api.patch(
        "/api/v1/profile",
        headers=a.headers,
        json={
            "preferences": {
                "day_mode": "minimum",
                "minimum_day_minutes": 60,
                "normal_day_minutes": 150,
                "deep_work_day_minutes": 270,
                "preferred_session_minutes": 45,
                "break_minutes": 15,
                "latest_work_time": "20:00",
                "sleep_start": "22:00",
                "sleep_end": "06:00",
            }
        },
    )
    assert upd.status_code == 200, upd.text
    prefs_out = upd.json()["preferences"]
    assert prefs_out["day_mode"] == "minimum" and prefs_out["active_day_budget_minutes"] == 60
    assert prefs_out["preferred_session_minutes"] == 45

    # Open 18:00-23:00 availability (22:00-23:00 must still be protected by default/configured sleep_start 22:00).
    for wd in range(1, 8):
        await api.post(
            "/api/v1/availability",
            headers=a.headers,
            json={"weekday": wd, "start_time": "18:00:00", "end_time": "23:00:00", "kind": "available"},
        )

    await api.post(
        "/api/v1/tasks",
        headers=a.headers,
        json={"title": "Deep algorithms", "priority": "high", "original_estimate_minutes": 90},
    )

    monday = datetime(2026, 12, 14, 0, 0, tzinfo=UTC) - timedelta(hours=5)
    week_end = monday + timedelta(days=3)
    gen = await api.post(
        "/api/v1/schedule/generate",
        headers={**a.headers, "Idempotency-Key": f"p10-{uuid4()}"},
        json={"start": monday.isoformat(), "end": week_end.isoformat(), "reason": "manual"},
    )
    assert gen.status_code == 200, gen.text

    sched = (
        await api.get(
            "/api/v1/schedule",
            headers=a.headers,
            params={"start": monday.isoformat(), "end": week_end.isoformat()},
        )
    ).json()
    items = sched["items"]
    assert len(items) == 2
    # Preferred 45m split produces 45m blocks; none touch sleep >=22:00 local (+05:00).
    for blk in items:
        s = datetime.fromisoformat(blk["start_at"])
        e = datetime.fromisoformat(blk["end_at"])
        assert int((e - s).total_seconds() // 60) == 45
        local_end_hour = (e + timedelta(hours=5)).hour
        assert local_end_hour <= 22

    # Export includes updated preferences; User B still has isolated defaults & RLS hides A's profile.
    export = (await api.get("/api/v1/account/export", headers=a.headers)).json()
    assert export["profile"]["preferences"]["day_mode"] == "minimum"
    prof_b = (await api.get("/api/v1/profile", headers=b.headers)).json()
    assert prof_b["preferences"]["day_mode"] == "normal"

    conn = await db_connect()
    try:
        async with conn.transaction():
            await conn.execute("set local role authenticated")
            await conn.execute("select set_config('request.jwt.claims', $1, true)", json.dumps({"sub": str(b.id)}))
            assert await conn.fetchval("select count(*) from public.profiles where id = $1", a.id) == 0
    finally:
        await conn.close()
