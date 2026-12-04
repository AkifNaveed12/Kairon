"""Shared fixtures for tests that run against the dev Supabase project (opt in: KAIRON_TEST_ENV=real)."""

import secrets
from collections.abc import AsyncIterator
from dataclasses import dataclass
from uuid import UUID

import asyncpg
import httpx
import pytest
from httpx import ASGITransport, AsyncClient

from app.core.config import get_settings
from app.main import create_app


@dataclass
class TestUser:
    __test__ = False

    id: UUID
    token: str

    @property
    def headers(self) -> dict[str, str]:
        return {"Authorization": f"Bearer {self.token}"}


def admin_headers() -> dict[str, str]:
    key = get_settings().supabase_service_role_key
    return {"apikey": key, "Authorization": f"Bearer {key}"}


async def create_user(http: httpx.AsyncClient, name: str) -> TestUser:
    base = get_settings().supabase_base
    email, password = f"kairon-test-{secrets.token_hex(6)}@example.com", secrets.token_urlsafe(16)
    r = await http.post(
        f"{base}/auth/v1/admin/users",
        headers=admin_headers(),
        json={"email": email, "password": password, "email_confirm": True, "user_metadata": {"display_name": name}},
    )
    r.raise_for_status()
    user_id = UUID(r.json()["id"])
    r = await http.post(
        f"{base}/auth/v1/token?grant_type=password",
        headers={"apikey": get_settings().supabase_service_role_key},
        json={"email": email, "password": password},
    )
    r.raise_for_status()
    return TestUser(user_id, r.json()["access_token"])


@pytest.fixture(scope="session")
async def http() -> AsyncIterator[httpx.AsyncClient]:
    async with httpx.AsyncClient(timeout=15) as client:
        yield client


@pytest.fixture(scope="session")
async def api() -> AsyncIterator[AsyncClient]:
    async with AsyncClient(transport=ASGITransport(app=create_app()), base_url="http://test") as client:
        yield client


@pytest.fixture(scope="module")  # fresh pair per test module
async def users(http: httpx.AsyncClient) -> AsyncIterator[tuple[TestUser, TestUser]]:
    a, b = await create_user(http, "Test A"), await create_user(http, "Test B")
    yield a, b
    for u in (a, b):
        await http.delete(f"{get_settings().supabase_base}/auth/v1/admin/users/{u.id}", headers=admin_headers())


async def db_connect() -> asyncpg.Connection:
    return await asyncpg.connect(get_settings().database_url, statement_cache_size=0)
