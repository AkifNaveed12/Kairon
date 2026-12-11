"""Founding-user scenario (QA 2026-12-07): university 08:30-16:30, gym, 2h/day study toward 10h/week,
family hour, sleep by 00:00, wake 07:00 on 8:30-class days else 08:30; a missed session is replanned
inside the same week without touching sleep. Opt in: KAIRON_TEST_ENV=real"""

from datetime import date, datetime, time, timedelta
from zoneinfo import ZoneInfo

import pytest
from httpx import AsyncClient

from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")

TZ = ZoneInfo("Asia/Karachi")
EARLY_DAYS = {1, 4}  # Mon & Thu start at 08:30 → wake 07:00; other days wake 08:30
COMMITMENTS = [  # (title, weekdays, start, end)
    ("Gym", [1, 2, 3, 4, 5], "17:00", "18:30"),
    ("Family time", [1, 2, 3, 4, 5, 6, 7], "21:00", "22:00"),
]


def _local(d: date, hhmm: str) -> datetime:
    h, m = map(int, hhmm.split(":"))
    return datetime.combine(d, time(h, m), tzinfo=TZ)


def _forbidden(day: date) -> list[tuple[datetime, datetime]]:
    """Every interval no study block may touch on a local day."""
    wake = "07:00" if day.isoweekday() in EARLY_DAYS else "08:30"
    out = [(_local(day, "00:00"), _local(day, wake)), (_local(day, "23:00"), _local(day, "23:59"))]
    if day.isoweekday() <= 5:
        out.append((_local(day, "08:30"), _local(day, "16:30")))
    out += [(_local(day, s), _local(day, e)) for _, wds, s, e in COMMITMENTS if day.isoweekday() in wds]
    return out


async def test_student_week_respects_routine_and_replans_missed_session_within_week(
    api: AsyncClient, users: tuple[TestUser, TestUser]
) -> None:
    a, _ = users
    h = a.headers
    r = await api.patch(
        "/api/v1/profile",
        headers=h,
        json={
            "timezone": "Asia/Karachi",
            "preferences": {
                "day_mode": "normal",
                "normal_day_minutes": 120,
                "preferred_session_minutes": 120,
                "break_minutes": 10,
                "latest_work_time": "23:00",
                "sleep_start": "00:00",
                "sleep_end": "07:00",
            },
        },
    )
    assert r.status_code == 200, r.text

    for wd in range(1, 8):
        wake = "07:00" if wd in EARLY_DAYS else "08:30"
        r = await api.post(
            "/api/v1/availability",
            headers=h,
            json={"weekday": wd, "start_time": "00:00:00", "end_time": f"{wake}:00", "kind": "sleep"},
        )
        assert r.status_code == 201, r.text
        if wd <= 5:
            r = await api.post(
                "/api/v1/availability",
                headers=h,
                json={"weekday": wd, "start_time": "08:30:00", "end_time": "16:30:00", "kind": "blocked"},
            )
            assert r.status_code == 201, r.text

    now_local = datetime.now(TZ)
    today = now_local.date()
    for title, wds, s, e in COMMITMENTS:
        r = await api.post(
            "/api/v1/calendar/events",
            headers=h,
            json={
                "title": title,
                "start_at": _local(today, s).isoformat(),
                "end_at": _local(today, e).isoformat(),
                "recurrence_weekdays": wds,
            },
        )
        assert r.status_code == 201, r.text

    week_end = _local(today - timedelta(days=today.weekday()) + timedelta(days=7), "00:00")  # next Monday 00:00
    goal = (await api.post("/api/v1/goals", headers=h, json={"title": "Backend with FastAPI"})).json()
    # 10 h/week at 2 h/day only fits from Monday; later in the week ask for what the remaining full days can hold.
    minutes = min(600, 120 * max(1, 6 - today.weekday()))
    target = await api.post("/api/v1/weekly-targets", headers=h, json={"goal_id": goal["id"], "target_value": minutes})
    assert target.status_code == 201, target.text
    task = await api.post(
        "/api/v1/tasks",
        headers=h,
        json={
            "title": "FastAPI backend study",
            "goal_id": goal["id"],
            "weekly_target_id": target.json()["id"],
            "original_estimate_minutes": minutes,
            "preferred_time": "evening",
            "deadline": (week_end - timedelta(hours=1)).isoformat(),
        },
    )
    assert task.status_code == 201, task.text
    task_id = task.json()["id"]

    r = await api.post(
        "/api/v1/schedule/generate", headers=h, json={"start": now_local.isoformat(), "end": week_end.isoformat()}
    )
    assert r.status_code in (200, 201, 202), r.text

    async def study_blocks() -> list[dict]:
        r = await api.get(
            "/api/v1/schedule",
            headers=h,
            params={"start": now_local.isoformat(), "end": week_end.isoformat()},
        )
        assert r.status_code == 200, r.text
        return sorted(
            (b for b in r.json()["items"] if b.get("task_id") == task_id and b["status"] == "planned"),
            key=lambda b: b["start_at"],
        )

    def check(blocks: list[dict]) -> int:
        per_day: dict[date, int] = {}
        for b in blocks:
            s = datetime.fromisoformat(b["start_at"]).astimezone(TZ)
            e = datetime.fromisoformat(b["end_at"]).astimezone(TZ)
            print(f"  {s:%a %d %H:%M}-{e:%H:%M}")
            assert e <= week_end, f"block {s} spills past the current week"
            for fs, fe in _forbidden(s.date()):
                assert e <= fs or s >= fe, f"block {s:%a %H:%M}-{e:%H:%M} overlaps forbidden {fs:%H:%M}-{fe:%H:%M}"
            per_day[s.date()] = per_day.get(s.date(), 0) + int((e - s).total_seconds() // 60)
        assert all(m <= 120 for m in per_day.values()), per_day
        return sum(per_day.values())

    before = await study_blocks()
    print("planned:")
    planned = check(before)
    assert before, "no study planned this week"

    r = await api.post(f"/api/v1/schedule/blocks/{before[0]['id']}/miss", headers=h, json={"reschedule": True})
    assert r.status_code in (200, 201), r.text
    after = await study_blocks()
    print("after missing the first session:")
    replanned = check(after)
    print(f"planned={planned}m after_miss={replanned}m")
    assert before[0]["id"] not in {b["id"] for b in after}
    # The missed minutes come back inside this week (a weekend run may simply have no room left).
    assert replanned == planned or now_local.isoweekday() >= 6
