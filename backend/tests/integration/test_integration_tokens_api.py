"""Connecting integrations with a pasted key (or the shared Notion demo workspace) against the real providers.

Opt in: KAIRON_TEST_ENV=real
"""

import pytest
from httpx import AsyncClient

from app.core.config import get_settings
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


async def _status(api: AsyncClient, user: TestUser, provider: str) -> dict[str, object]:
    res = await api.get("/api/v1/integrations", headers=user.headers)
    return next(i for i in res.json()["items"] if i["provider"] == provider)


async def test_bad_keys_are_rejected_and_nothing_is_stored(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, _ = users
    for provider in ("github", "notion", "youtube"):
        res = await api.post(
            f"/api/v1/integrations/{provider}/token", json={"token": "not-a-real-key-123"}, headers=a.headers
        )
        assert res.status_code == 422, (provider, res.text)
        assert res.json()["error"]["code"] == "INVALID_TOKEN"
    assert (await _status(api, a, "github"))["status"] != "connected"
    assert (await api.post("/api/v1/integrations/github/token", json={}, headers=a.headers)).status_code == 422
    assert (await api.post("/api/v1/integrations/slack/token", json={}, headers=a.headers)).status_code == 422


@pytest.mark.skipif(not get_settings().notion_api_token, reason="no shared Notion token configured")
async def test_shared_notion_workspace_connects_lists_and_disconnects(
    api: AsyncClient, users: tuple[TestUser, TestUser]
) -> None:
    a, b = users
    res = await api.post("/api/v1/integrations/notion/token", json={}, headers=a.headers)
    assert res.status_code == 200, res.text
    assert res.json()["status"] == "connected"
    items = await api.get("/api/v1/integrations/notion/items", headers=a.headers)
    assert items.status_code == 200, items.text
    assert isinstance(items.json(), list)
    # Another user is unaffected until they connect themselves.
    assert (await api.get("/api/v1/integrations/notion/items", headers=b.headers)).status_code == 409
    out = await api.post("/api/v1/integrations/notion/disconnect", headers=a.headers)
    assert out.status_code == 200 and out.json()["status"] == "disconnected"
    # The shared token was not revoked: connecting again still works.
    again = await api.post("/api/v1/integrations/notion/token", json={}, headers=a.headers)
    assert again.status_code == 200, again.text


@pytest.mark.skipif(not get_settings().youtube_api_key, reason="no YouTube key configured")
async def test_own_youtube_key_is_used(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, _ = users
    key = get_settings().youtube_api_key
    res = await api.post("/api/v1/integrations/youtube/token", json={"token": key}, headers=a.headers)
    assert res.status_code == 200, res.text
    meta = await api.get(
        "/api/v1/integrations/youtube/metadata",
        params={"url": "https://www.youtube.com/watch?v=jNQXAC9IVRw"},
        headers=a.headers,
    )
    assert meta.status_code == 200, meta.text
