"""Profile/account API against the dev Supabase project. Opt in: KAIRON_TEST_ENV=real uv run pytest tests/integration"""

import json

import asyncpg
import httpx
import pytest
from httpx import AsyncClient

from app.core.config import get_settings
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, admin_headers, create_user, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


async def test_ready(api: AsyncClient) -> None:
    assert (await api.get("/ready")).json() == {"status": "ready"}


async def test_trigger_created_profile_with_name(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, _ = users
    body = (await api.get("/api/v1/profile", headers=a.headers)).json()
    assert body["id"] == str(a.id)
    assert body["display_name"] == "Test A"
    assert body["onboarding_completed"] is False and body["domains"] == []


async def test_patch_round_trip_and_isolation(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    r = await api.patch(
        "/api/v1/profile",
        headers=a.headers,
        json={"timezone": "Asia/Karachi", "domains": ["studies", "work"], "onboarding_completed": True},
    )
    assert r.status_code == 200, r.text
    assert r.json()["timezone"] == "Asia/Karachi" and r.json()["domains"] == ["studies", "work"]
    other = (await api.get("/api/v1/profile", headers=b.headers)).json()
    assert other["id"] == str(b.id) and other["timezone"] == "UTC" and other["onboarding_completed"] is False


async def test_client_cannot_choose_owner(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    r = await api.patch("/api/v1/profile", headers=a.headers, json={"id": str(b.id), "display_name": "pwned"})
    assert r.status_code == 422
    assert (await api.get("/api/v1/profile", headers=b.headers)).json()["display_name"] == "Test B"


async def test_rls_hides_other_users_rows(users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    conn = await db_connect()
    try:
        async with conn.transaction():
            await conn.execute("set local role authenticated")
            claims = json.dumps({"sub": str(a.id), "role": "authenticated"})
            await conn.execute("select set_config('request.jwt.claims', $1, true)", claims)
            assert await conn.fetchval("select count(*) from public.profiles where id = $1", a.id) == 1
            assert await conn.fetchval("select count(*) from public.profiles where id = $1", b.id) == 0
            assert await conn.execute("update public.profiles set display_name = 'x' where id = $1", b.id) == "UPDATE 0"
            assert await conn.fetchval("select count(*) from public.audit_logs") == 0
            with pytest.raises(asyncpg.InsufficientPrivilegeError):
                await conn.execute("insert into public.profiles (id) values ($1)", b.id)
    finally:
        await conn.close()


async def test_export_and_delete_account(api: AsyncClient, http: httpx.AsyncClient) -> None:
    user = await create_user(http, "Doomed")
    export = (await api.get("/api/v1/account/export", headers=user.headers)).json()
    assert export["profile"]["id"] == str(user.id)
    assert {"goals", "roadmap_items", "resources", "resource_links", "calendar_events"} <= export.keys()

    assert (await api.delete("/api/v1/account", headers=user.headers)).status_code == 204
    r = await http.get(f"{get_settings().supabase_base}/auth/v1/admin/users/{user.id}", headers=admin_headers())
    assert r.status_code == 404
    conn = await db_connect()
    try:
        assert await conn.fetchval("select count(*) from public.profiles where id = $1", user.id) == 0
        assert (
            await conn.fetchval(
                "select count(*) from public.audit_logs where user_id = $1 and action = 'account.deleted'", user.id
            )
            == 1
        )
    finally:
        await conn.close()
