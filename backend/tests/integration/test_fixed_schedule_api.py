"""Calendar events + availability against the dev Supabase project. Opt in: KAIRON_TEST_ENV=real"""

import json

import pytest
from httpx import AsyncClient

from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")

LECTURE = {
    "title": "Data Structures",
    "start_at": "2026-09-21T08:00:00+05:00",  # Monday
    "end_at": "2026-09-21T10:00:00+05:00",
    "timezone": "Asia/Karachi",
    "recurrence_weekdays": [1, 3],
}


async def test_event_crud_conflicts_and_occurrences(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    r = await api.post("/api/v1/calendar/events", headers=a.headers, json=LECTURE)
    assert r.status_code == 201, r.text
    event = r.json()
    assert event["version"] == 1 and event["source"] == "manual"

    clash = LECTURE | {"title": "Lab", "start_at": "2026-10-07T09:30:00+05:00", "end_at": "2026-10-07T11:00:00+05:00"}
    clash.pop("recurrence_weekdays")
    r = await api.post("/api/v1/calendar/events", headers=a.headers, json=clash)
    assert r.status_code == 409 and r.json()["error"]["code"] == "SCHEDULE_CONFLICT"
    assert r.json()["error"]["fields"]["conflict_event_id"] == event["id"]

    flexible = await api.post("/api/v1/calendar/events", headers=a.headers, json=clash | {"is_fixed": False})
    assert flexible.status_code == 201  # non-fixed events may overlap

    r = await api.get(
        "/api/v1/calendar/occurrences",
        headers=a.headers,
        params={"start": "2026-09-21T00:00:00+05:00", "end": "2026-09-28T00:00:00+05:00"},
    )
    assert [o["start_at"][:10] for o in r.json()] == ["2026-09-21", "2026-09-23"]

    stale = await api.patch(f"/api/v1/calendar/events/{event['id']}", headers=a.headers, json={"version": 9})
    assert stale.status_code == 409 and stale.json()["error"]["code"] == "VERSION_CONFLICT"
    url = f"/api/v1/calendar/events/{event['id']}"
    r = await api.patch(url, headers=a.headers, json={"title": "DSA", "version": 1})
    assert r.status_code == 200 and r.json()["version"] == 2

    # B can neither see nor touch A's event (404, not 403 — ids don't leak).
    assert (await api.get(f"/api/v1/calendar/events/{event['id']}", headers=b.headers)).status_code == 404
    assert (await api.delete(f"/api/v1/calendar/events/{event['id']}", headers=b.headers)).status_code == 404
    assert (await api.get("/api/v1/calendar/events", headers=b.headers)).json()["pagination"]["total"] == 0

    page = (await api.get("/api/v1/calendar/events", headers=a.headers, params={"limit": 1})).json()
    assert page["pagination"] == {"page": 1, "limit": 1, "total": 2, "has_next": True}
    assert (await api.delete(f"/api/v1/calendar/events/{event['id']}", headers=a.headers)).status_code == 204


async def test_event_validation(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, _ = users
    backwards = LECTURE | {"end_at": "2026-09-21T07:00:00+05:00"}
    r = await api.post("/api/v1/calendar/events", headers=a.headers, json=backwards)
    assert r.status_code == 422 and "end_at" in r.json()["error"]["fields"]
    naive = LECTURE | {"start_at": "2026-09-21T08:00:00"}
    assert (await api.post("/api/v1/calendar/events", headers=a.headers, json=naive)).status_code == 422
    bad_days = LECTURE | {"recurrence_weekdays": [8]}
    assert (await api.post("/api/v1/calendar/events", headers=a.headers, json=bad_days)).status_code == 422
    huge = LECTURE | {"title": "x" * 201}
    assert (await api.post("/api/v1/calendar/events", headers=a.headers, json=huge)).status_code == 422


async def test_rules_and_free_time(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    await api.patch("/api/v1/profile", headers=a.headers, json={"timezone": "Asia/Karachi"})
    for rule in (
        {"weekday": 2, "start_time": "08:00", "end_time": "22:00"},
        {"weekday": 2, "start_time": "23:00", "end_time": "07:00", "kind": "sleep"},
    ):
        r = await api.post("/api/v1/availability", headers=a.headers, json=rule)
        assert r.status_code == 201, r.text
    busy = {"title": "Gym", "start_at": "2026-09-22T12:00:00+05:00", "end_at": "2026-09-22T13:00:00+05:00"}
    assert (await api.post("/api/v1/calendar/events", headers=a.headers, json=busy)).status_code == 201

    day = {"start": "2026-09-22", "end": "2026-09-22"}
    r = await api.get("/api/v1/availability/free", headers=a.headers, params=day)
    assert r.status_code == 200, r.text
    assert [(w["start_at"][11:16], w["end_at"][11:16], w["minutes"]) for w in r.json()] == [
        ("03:00", "07:00", 240),  # 08:00–12:00 Karachi, in UTC
        ("08:00", "17:00", 540),
    ]
    rule_id = (await api.get("/api/v1/availability", headers=a.headers)).json()["items"][0]["id"]
    assert (await api.delete(f"/api/v1/availability/{rule_id}", headers=b.headers)).status_code == 404
    long = {"start": "2026-09-01", "end": "2026-12-01"}
    assert (await api.get("/api/v1/availability/free", headers=a.headers, params=long)).status_code == 422


async def test_rls_isolates_schedule_tables(users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    conn = await db_connect()
    try:
        async with conn.transaction():
            await conn.execute("set local role authenticated")
            claims = json.dumps({"sub": str(b.id), "role": "authenticated"})
            await conn.execute("select set_config('request.jwt.claims', $1, true)", claims)
            for table in ("calendar_events", "availability_rules"):
                assert await conn.fetchval(f"select count(*) from public.{table} where user_id = $1", a.id) == 0  # noqa: S608
            assert await conn.execute("delete from public.calendar_events where user_id = $1", a.id) == "DELETE 0"
    finally:
        await conn.close()
