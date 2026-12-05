"""Phase 17 n8n triggers: auth, invalid payloads, idempotent re-runs, eligibility.

Opt in: KAIRON_TEST_ENV=real
"""

from uuid import uuid4

import pytest
from httpx import AsyncClient

from app.core.config import get_settings
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")

TOKEN = "n8n-test-token"


async def test_internal_triggers_auth_idempotency_and_eligibility(
    api: AsyncClient, users: tuple[TestUser, TestUser], monkeypatch: pytest.MonkeyPatch
) -> None:
    a, b = users
    monkeypatch.setattr(get_settings(), "internal_api_token", TOKEN)
    auth = {"Authorization": f"Bearer {TOKEN}"}
    run = f"test-{uuid4().hex[:12]}"
    url = "/api/v1/internal/triggers/github-sync"

    # A user's Supabase JWT is not the internal token; neither is nothing.
    assert (await api.post(url, json={"run_key": run}, headers=a.headers)).status_code == 401
    assert (await api.post(url, json={"run_key": run})).status_code == 401
    assert (await api.post(url, json={"run_key": "bad key!"}, headers=auth)).status_code == 422
    assert (await api.post(url, json={"run_key": run, "extra": 1}, headers=auth)).status_code == 422
    assert (
        await api.post("/api/v1/internal/triggers/drop-tables", json={"run_key": run}, headers=auth)
    ).status_code == 422

    db = await db_connect()
    try:
        # A has GitHub connected; B needs reauthorization and must be left alone.
        await db.execute(
            "insert into public.integrations (user_id, provider, status) values ($1, 'github', 'connected'),"
            " ($2, 'github', 'reauthorization_required')",
            a.id,
            b.id,
        )
        first = await api.post(url, json={"run_key": run}, headers=auth)
        assert first.status_code == 200, first.text
        again = await api.post(url, json={"run_key": run}, headers=auth)  # n8n retry of the same slot
        assert again.status_code == 200
        later = await api.post(url, json={"run_key": run + "-next"}, headers=auth)  # next slot, job still queued
        assert later.status_code == 200

        async def jobs(user: TestUser, job_type: str) -> int:
            n: int = await db.fetchval(
                "select count(*) from public.jobs where user_id = $1 and type = $2", user.id, job_type
            )
            return n

        assert await jobs(a, "github.sync") == 1
        assert await jobs(b, "github.sync") == 0

        # Weekly review reaches onboarded users only.
        await db.execute("update public.profiles set onboarding_completed = true where id = $1", a.id)
        await db.execute("update public.profiles set onboarding_completed = false where id = $1", b.id)
        review = await api.post("/api/v1/internal/triggers/weekly-review", json={"run_key": run}, headers=auth)
        assert review.status_code == 200, review.text
        assert await jobs(a, "schedule.reschedule") == 1
        assert await jobs(b, "schedule.reschedule") == 0
        payload = await db.fetchval(
            "select payload->>'reason' from public.jobs where user_id = $1 and type = 'schedule.reschedule'", a.id
        )
        assert payload == "system"
    finally:
        # Other dev accounts may have picked up jobs from this run slot; don't leave them queued.
        await db.execute("delete from public.jobs where idempotency_key like $1", f"n8n:%:{run}%")
        await db.close()
