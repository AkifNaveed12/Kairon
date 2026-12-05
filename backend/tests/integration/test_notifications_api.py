"""Phase 20 notifications: producers, dedupe, preferences, daily cap, quiet hours, read/dismiss, RLS, Realtime.

Opt in: KAIRON_TEST_ENV=real
"""

from datetime import UTC, datetime, time, timedelta

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient

from app.core.database import get_sessionmaker
from app.modules.integrations.providers.errors import ReauthRequiredError
from app.modules.integrations.providers.github.adapter import GitHubRepo, HttpxGitHubAdapter, get_github_adapter
from app.modules.integrations.security import encrypt_token
from app.modules.notifications import service as notifications
from app.modules.notifications.schemas import PreferencesIn
from app.modules.rescheduling import service as rescheduling
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


class _RevokedGitHub(HttpxGitHubAdapter):
    async def list_repos(self, access_token: str) -> list[GitHubRepo]:
        raise ReauthRequiredError("GitHub access was revoked. Reconnect.")


async def _feed(api: AsyncClient, user: TestUser) -> dict[str, object]:
    res = await api.get("/api/v1/notifications", headers=user.headers)
    assert res.status_code == 200, res.text
    out: dict[str, object] = res.json()
    return out


async def _notify(user: TestUser, category: str, key: str) -> bool:
    async with get_sessionmaker().begin() as db:
        return await notifications.notify(db, user.id, category, f"Test {key}", dedupe_key=key, deep_link="/today")


async def test_notifications_producers_rules_and_rls(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    assert await _feed(api, a) == {"items": [], "unread_count": 0}
    prefs = (await api.get("/api/v1/notifications/preferences", headers=a.headers)).json()
    assert prefs == {"disabled_categories": [], "quiet_hours_start": None, "quiet_hours_end": None}

    # Producer 1: a revoked GitHub grant leaves one "reconnect" notice (deduped per day).
    db = await db_connect()
    try:
        integration_id = await db.fetchval(
            "insert into public.integrations (user_id, provider, status, external_account_id)"
            " values ($1, 'github', 'connected', 'octo') returning id",
            a.id,
        )
        await db.execute(
            "insert into public.integration_tokens (integration_id, user_id, encrypted_access_token)"
            " values ($1, $2, $3)",
            integration_id,
            a.id,
            encrypt_token("gh-token"),
        )
    finally:
        await db.close()
    transport: ASGITransport = api._transport  # type: ignore[assignment]
    fastapi_app: FastAPI = transport.app  # type: ignore[assignment]
    revoked = _RevokedGitHub()
    fastapi_app.dependency_overrides[get_github_adapter] = lambda: revoked
    try:
        assert (await api.get("/api/v1/integrations/github/repos", headers=a.headers)).status_code == 409
    finally:
        fastapi_app.dependency_overrides.clear()
    feed = await _feed(api, a)
    items = feed["items"]
    assert isinstance(items, list) and [(i["category"], i["title"]) for i in items] == [
        ("integration", "Reconnect GitHub")
    ]
    assert items[0]["deep_link"] == "/settings" and "token" not in str(items[0]).lower()

    # Producer 2: the weekly review (system replan) that moves sessions notifies; manual replans don't.
    await api.post("/api/v1/tasks", json={"title": "Revise graphs", "original_estimate_minutes": 60}, headers=a.headers)
    assert (await api.post("/api/v1/schedule/generate", json={}, headers=a.headers)).status_code == 200
    now = datetime.now(UTC)
    window = {"start": now.isoformat(), "end": (now + timedelta(days=14)).isoformat()}
    blocks = [
        x
        for x in (await api.get("/api/v1/schedule", params=window, headers=a.headers)).json()["items"]
        if x.get("task_id")
    ]
    assert blocks
    db = await db_connect()
    try:  # a commitment appears on top of the planned block without its own replan (e.g. imported overnight)
        await db.execute(
            "insert into public.calendar_events (user_id, title, start_at, end_at) values ($1, 'Lab', $2, $3)",
            a.id,
            datetime.fromisoformat(blocks[0]["start_at"]),
            datetime.fromisoformat(blocks[0]["end_at"]),
        )
    finally:
        await db.close()
    async with get_sessionmaker().begin() as session:
        await rescheduling.reschedule(session, a.id, reason="system")
    categories = [i["category"] for i in (await _feed(api, a))["items"]]  # type: ignore[union-attr]
    assert categories.count("weekly_review") == 1

    # Dedupe, disabled category, daily cap.
    assert await _notify(a, "deadline_warning", "dup-1") is True
    assert await _notify(a, "deadline_warning", "dup-1") is False
    put = await api.put(
        "/api/v1/notifications/preferences", json={"disabled_categories": ["missed_session"]}, headers=a.headers
    )
    assert put.status_code == 200 and put.json()["disabled_categories"] == ["missed_session"]
    assert await _notify(a, "missed_session", "off-1") is False
    results = [await _notify(a, "deadline_warning", f"cap-{i}") for i in range(6)]
    assert results.count(True) == 4  # 1 earlier + 4 = DAILY_CAP of 5

    # Quiet hours (profile timezone): a notice created inside the window stays hidden until it ends.
    async with get_sessionmaker().begin() as session:
        await notifications.set_preferences(
            session, a.id, PreferencesIn(quiet_hours_start=time(0, 0), quiet_hours_end=time(23, 59))
        )
    before = (await _feed(api, a))["unread_count"]
    assert await _notify(a, "session_reminder", "quiet-1") is True
    after = await _feed(api, a)
    assert after["unread_count"] == before
    assert all(i["title"] != "Test quiet-1" for i in after["items"])  # type: ignore[union-attr]
    bad = await api.put("/api/v1/notifications/preferences", json={"quiet_hours_start": "22:00"}, headers=a.headers)
    assert bad.status_code == 422

    # Read, dismiss, read-all; other users get 404.
    first = after["items"][0]  # type: ignore[index]
    assert (await api.post(f"/api/v1/notifications/{first['id']}/read", headers=b.headers)).status_code == 404
    assert (await api.post(f"/api/v1/notifications/{first['id']}/read", headers=a.headers)).status_code == 204
    assert (await _feed(api, a))["unread_count"] == before - 1  # type: ignore[operator]
    assert (await api.post(f"/api/v1/notifications/{first['id']}/dismiss", headers=a.headers)).status_code == 204
    assert all(i["id"] != first["id"] for i in (await _feed(api, a))["items"])  # type: ignore[union-attr]
    assert (await api.post("/api/v1/notifications/read-all", headers=a.headers)).json()["updated"] >= 1
    assert (await _feed(api, a))["unread_count"] == 0

    db = await db_connect()
    try:
        async with db.transaction():
            await db.execute("select set_config('request.jwt.claim.sub', $1, true)", str(b.id))
            await db.execute("set local role authenticated")
            assert await db.fetchval("select count(*) from public.notifications") == 0
        with pytest.raises(Exception, match="row-level security"):
            async with db.transaction():
                await db.execute("select set_config('request.jwt.claim.sub', $1, true)", str(a.id))
                await db.execute("set local role authenticated")
                await db.execute(
                    "insert into public.notifications (user_id, category, title, dedupe_key)"
                    " values ($1, 'integration', 'x', 'x')",
                    a.id,
                )
        assert (
            await db.fetchval(
                "select count(*) from pg_publication_tables"
                " where pubname = 'supabase_realtime' and tablename = 'notifications'"
            )
            == 1
        )
    finally:
        await db.close()
