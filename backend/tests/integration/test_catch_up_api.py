"""Skipped-day catch-up: past planned sessions become missed and their work is replanned ahead.

Opt in: KAIRON_TEST_ENV=real
"""

from datetime import UTC, datetime, timedelta
from uuid import UUID

import pytest
from httpx import AsyncClient

from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


async def test_catch_up_marks_skipped_sessions_missed_and_replans(
    api: AsyncClient, users: tuple[TestUser, TestUser]
) -> None:
    a, b = users
    task = await api.post(
        "/api/v1/tasks",
        headers=a.headers,
        json={"title": "Daily learning", "original_estimate_minutes": 120, "priority": "high"},
    )
    assert task.status_code == 201, task.text
    task_id = UUID(task.json()["id"])

    # Yesterday's 2-hour session that was never started; plus one completed session that must stay as it is.
    yesterday = datetime.now(UTC) - timedelta(days=1)
    conn = await db_connect()
    try:
        skipped = await conn.fetchval(
            "insert into schedule_blocks (user_id, task_id, title, start_at, end_at) "
            "values ($1, $2, 'Daily learning', $3, $4) returning id",
            a.id, task_id, yesterday, yesterday + timedelta(hours=2),
        )  # fmt: skip
        done = await conn.fetchval(
            "insert into schedule_blocks (user_id, task_id, title, status, start_at, end_at) "
            "values ($1, $2, 'Daily learning', 'completed', $3, $4) returning id",
            a.id, task_id, yesterday - timedelta(hours=3), yesterday - timedelta(hours=2),
        )  # fmt: skip

        r = await api.post("/api/v1/schedule/catch-up", headers=a.headers)
        assert r.status_code == 200, r.text
        body = r.json()
        assert body["missed_count"] == 1 and body["rescheduling"]["triggered"] is True

        assert await conn.fetchval("select status from schedule_blocks where id = $1", skipped) == "missed"
        assert await conn.fetchval("select status from schedule_blocks where id = $1", done) == "completed"
        # The skipped work is still owed and is planned again in the future.
        assert await conn.fetchval("select remaining_minutes from tasks where id = $1", task_id) == 120
        future = await conn.fetchval(
            "select count(*) from schedule_blocks where task_id = $1 and status = 'planned' and start_at > now()",
            task_id,
        )
        assert future >= 1

        # Idempotent: nothing left to catch up; the other user is untouched.
        assert (await api.post("/api/v1/schedule/catch-up", headers=a.headers)).json()["missed_count"] == 0
        assert (await api.post("/api/v1/schedule/catch-up", headers=b.headers)).json()["missed_count"] == 0
    finally:
        await conn.close()
