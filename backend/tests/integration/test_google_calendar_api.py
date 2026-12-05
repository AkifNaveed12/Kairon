"""Phase 15 Google Calendar OAuth, sync, expiry/refresh, revocation, outage & RLS tests.

Opt in: KAIRON_TEST_ENV=real
"""

from datetime import UTC, datetime, timedelta
from uuid import UUID

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient
from sqlalchemy import text

from app.core.config import get_settings
from app.modules.integrations.providers.errors import (
    ProviderUnavailableError,
    ReauthRequiredError,
    SyncCursorExpiredError,
)
from app.modules.integrations.providers.google_calendar.adapter import (
    GOOGLE_CALENDAR_SCOPE,
    GoogleSyncPage,
    HttpxGoogleCalendarAdapter,
    NormalizedGoogleEvent,
    OAuthTokenBundle,
)
from app.modules.integrations.router import get_google_calendar_adapter
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


class _StubGoogleAdapter(HttpxGoogleCalendarAdapter):
    def __init__(self) -> None:
        super().__init__()
        self.mode: str = "sync1"
        self.refreshed: int = 0
        self.revoked_tokens: list[str] = []
        self.exported_calls: list[tuple[str | None, str]] = []
        self.last_access_token: str | None = None

    async def exchange_code(
        self, *, client_id: str, client_secret: str, redirect_uri: str, code: str, code_verifier: str
    ) -> OAuthTokenBundle:
        return OAuthTokenBundle(
            access_token="access-token-initial",
            refresh_token="refresh-token-secret",
            expires_at=datetime.now(UTC) + timedelta(hours=1),
            scopes=[GOOGLE_CALENDAR_SCOPE],
            account_id="google-user-123",
        )

    async def refresh_access_token(self, *, client_id: str, client_secret: str, refresh_token: str) -> OAuthTokenBundle:
        self.refreshed += 1
        if self.mode == "revoked":
            raise ReauthRequiredError("Google Calendar access revoked by user.")
        return OAuthTokenBundle(
            access_token="access-token-refreshed",
            refresh_token=refresh_token,
            expires_at=datetime.now(UTC) + timedelta(hours=1),
            scopes=[GOOGLE_CALENDAR_SCOPE],
        )

    async def revoke_token(self, token: str) -> None:
        self.revoked_tokens.append(token)

    async def fetch_events(
        self,
        access_token: str,
        *,
        sync_token: str | None,
        time_min: datetime,
        time_max: datetime,
        user_timezone: str,
    ) -> GoogleSyncPage:
        self.last_access_token = access_token
        base = datetime(2026, 12, 10, 9, 0, tzinfo=UTC)
        if self.mode == "outage":
            raise ProviderUnavailableError("Google Calendar returned 503.")
        if self.mode == "revoked":
            raise ReauthRequiredError("Token rejected by Google.")
        if self.mode == "cursor_expired" and sync_token is not None:
            raise SyncCursorExpiredError("410 Gone")
        if self.mode == "sync1":
            return GoogleSyncPage(
                events=[
                    NormalizedGoogleEvent(
                        external_id="gcal-1",
                        title="CS Lecture",
                        start_at=base,
                        end_at=base + timedelta(hours=1),
                        timezone="UTC",
                        location="Room 204",
                    ),
                    NormalizedGoogleEvent(
                        external_id="gcal-2",
                        title="Lab Meeting",
                        start_at=base + timedelta(hours=2),
                        end_at=base + timedelta(hours=3),
                        timezone="UTC",
                        location=None,
                    ),
                ],
                next_sync_token="cursor-1",
            )
        # sync2: update gcal-1, cancel/delete gcal-2.
        return GoogleSyncPage(
            events=[
                NormalizedGoogleEvent(
                    external_id="gcal-1",
                    title="CS Lecture (Moved)",
                    start_at=base + timedelta(minutes=30),
                    end_at=base + timedelta(hours=1, minutes=30),
                    timezone="UTC",
                    location="Room 305",
                ),
                NormalizedGoogleEvent(
                    external_id="gcal-2",
                    title="Lab Meeting",
                    start_at=base,
                    end_at=base + timedelta(hours=1),
                    timezone="UTC",
                    location=None,
                    is_cancelled=True,
                ),
            ],
            next_sync_token="cursor-2",
        )

    async def upsert_event(
        self,
        access_token: str,
        *,
        external_event_id: str | None,
        title: str,
        start_at: datetime,
        end_at: datetime,
        timezone: str,
        kairon_block_id: str,
    ) -> str:
        self.exported_calls.append((external_event_id, kairon_block_id))
        return external_event_id or f"g-out-{kairon_block_id[:8]}"


async def test_google_calendar_oauth_sync_refresh_outage_revocation_and_rls(
    api: AsyncClient, users: tuple[TestUser, TestUser], monkeypatch: pytest.MonkeyPatch
) -> None:
    a, b = users
    settings = get_settings()
    monkeypatch.setattr(settings, "google_oauth_client_id", "test-google-client-id")
    monkeypatch.setattr(settings, "google_oauth_client_secret", "test-google-client-secret")
    monkeypatch.setattr(
        settings, "google_oauth_redirect_uri", "http://test/api/v1/integrations/google-calendar/callback"
    )

    stub = _StubGoogleAdapter()
    transport: ASGITransport = api._transport  # type: ignore[assignment]
    fastapi_app: FastAPI = transport.app  # type: ignore[assignment]
    fastapi_app.dependency_overrides[get_google_calendar_adapter] = lambda: stub

    try:
        # 1. List shows all providers disconnected and never leaks tokens.
        listed = await api.get("/api/v1/integrations", headers=a.headers)
        assert listed.status_code == 200
        g_entry = next(i for i in listed.json()["items"] if i["provider"] == "google_calendar")
        assert g_entry["status"] == "disconnected"
        assert "token" not in str(listed.json()).lower()

        # 2. Connect -> signed state -> tampered state fails -> valid callback succeeds & encrypts tokens.
        conn_res = await api.post("/api/v1/integrations/google-calendar/connect", headers=a.headers)
        assert conn_res.status_code == 200
        state = conn_res.json()["state"]
        assert "accounts.google.com/o/oauth2/v2/auth" in conn_res.json()["authorization_url"]

        bad_cb = await api.get(
            "/api/v1/integrations/google-calendar/callback",
            params={"code": "auth-code", "state": "tampered.jwt.state"},
        )
        assert bad_cb.status_code == 400

        cb = await api.get(
            "/api/v1/integrations/google-calendar/callback",
            params={"code": "auth-code-123", "state": state},
        )
        assert cb.status_code == 200, cb.text
        assert cb.json()["status"] == "connected"
        assert cb.json()["external_account_id"] == "google-user-123"

        # 3. Verify tokens are encrypted at rest and integration_tokens is unreachable via Data API (RLS).
        conn = await db_connect()
        try:
            enc_access = await conn.fetchval(
                "select encrypted_access_token from public.integration_tokens where user_id = $1", a.id
            )
            assert enc_access is not None and "access-token-initial" not in enc_access

            async with conn.transaction():
                await conn.execute("select set_config('request.jwt.claim.sub', $1, true)", str(a.id))
                await conn.execute("set local role authenticated")
                tok_rows = await conn.fetchval("select count(*) from public.integration_tokens")
                assert tok_rows == 0

            async with conn.transaction():
                await conn.execute("select set_config('request.jwt.claim.sub', $1, true)", str(b.id))
                await conn.execute("set local role authenticated")
                other_int = await conn.fetchval("select count(*) from public.integrations where user_id = $1", a.id)
                assert other_int == 0
        finally:
            await conn.close()

        # Seed a real task + schedule block to verify idempotent block export alongside import.
        await api.post(
            "/api/v1/tasks", json={"title": "Review Notes", "original_estimate_minutes": 45}, headers=a.headers
        )
        gen = await api.post("/api/v1/schedule/generate", json={}, headers=a.headers)
        assert gen.status_code == 200
        now = datetime.now(UTC)
        horizon = {"start": now.isoformat(), "end": (now + timedelta(days=14)).isoformat()}
        sched = await api.get("/api/v1/schedule", headers=a.headers, params=horizon)
        assert sched.status_code == 200, sched.text
        blocks = [b for b in sched.json()["items"] if b.get("task_id")]
        assert blocks, "generation should schedule the seeded task"
        block_ids = [blocks[0]["id"]]

        # 4. Sync #1 imports 2 events & exports block idempotently; Sync #2 updates, deletes & re-exports same mapping.
        sync1 = await api.post(
            "/api/v1/integrations/google-calendar/sync",
            json={"export_block_ids": block_ids},
            headers=a.headers,
        )
        assert sync1.status_code == 200, sync1.text
        assert sync1.json()["created"] == 2
        assert sync1.json()["exported"] == len(block_ids)

        stub.mode = "sync2"
        sync2 = await api.post(
            "/api/v1/integrations/google-calendar/sync",
            json={"export_block_ids": block_ids},
            headers=a.headers,
        )
        assert sync2.status_code == 200, sync2.text
        assert sync2.json()["updated"] == 1
        assert sync2.json()["deleted"] == 1
        if block_ids:
            # Second export reused the mapped external_event_id instead of creating a duplicate!
            assert stub.exported_calls[1][0] == f"g-out-{block_ids[0][:8]}"

        # Verify normalized imported event updated cleanly in calendar_events.
        events = (await api.get("/api/v1/calendar/events", headers=a.headers, params={"source": "google"})).json()[
            "items"
        ]
        assert len(events) == 1
        assert events[0]["title"] == "CS Lecture (Moved)"

        # 5. Token expiry triggers automatic refresh transparently; 410 syncToken falls back cleanly.
        conn = await db_connect()
        try:
            await conn.execute(
                "update public.integration_tokens set expires_at = now() - interval '5 minutes' where user_id = $1",
                a.id,
            )
        finally:
            await conn.close()
        stub.mode = "cursor_expired"
        sync3 = await api.post("/api/v1/integrations/google-calendar/sync", json={}, headers=a.headers)
        assert sync3.status_code == 200
        assert stub.refreshed == 1
        assert stub.last_access_token == "access-token-refreshed"

        # 6. Outage isolation: persists error state cleanly while local schedule keeps working!
        stub.mode = "outage"
        outage = await api.post("/api/v1/integrations/google-calendar/sync", json={}, headers=a.headers)
        assert outage.status_code == 200
        assert outage.json()["status"] == "error"
        after_outage_list = await api.get("/api/v1/integrations", headers=a.headers)
        g_err = next(i for i in after_outage_list.json()["items"] if i["provider"] == "google_calendar")
        assert g_err["status"] == "error"
        assert g_err["last_error"]
        window = {"start": "2026-12-01T00:00:00Z", "end": "2026-12-08T00:00:00Z"}
        assert (await api.get("/api/v1/schedule", headers=a.headers, params=window)).status_code == 200

        # 7. Revocation surfaces 409 REAUTHORIZATION_REQUIRED cleanly and persists status.
        stub.mode = "revoked"
        rev = await api.post("/api/v1/integrations/google-calendar/sync", json={}, headers=a.headers)
        assert rev.status_code == 409
        assert rev.json()["error"]["code"] == "REAUTHORIZATION_REQUIRED"

        # 8. Disconnect revokes provider access & wipes tokens/mappings.
        disc = await api.post("/api/v1/integrations/google-calendar/disconnect", headers=a.headers)
        assert disc.status_code == 200
        assert disc.json()["status"] == "disconnected"
        assert "refresh-token-secret" in stub.revoked_tokens

        conn = await db_connect()
        try:
            rem_tokens = await conn.fetchval(
                "select count(*) from public.integration_tokens where user_id = $1", UUID(str(a.id))
            )
            assert rem_tokens == 0
        finally:
            await conn.close()
    finally:
        fastapi_app.dependency_overrides.clear()
        _ = text("select 1")
