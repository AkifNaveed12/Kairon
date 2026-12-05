"""Phase 18 Notion: OAuth, listing, page→resource and row→task import, dedupe, missing/outage/revoked, RLS, disconnect.

Opt in: KAIRON_TEST_ENV=real
"""

from datetime import UTC, datetime

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient

from app.core.config import get_settings
from app.modules.integrations.providers.errors import ProviderUnavailableError, ReauthRequiredError, ResourceGoneError
from app.modules.integrations.providers.notion.adapter import (
    HttpxNotionAdapter,
    NotionItem,
    NotionToken,
    get_notion_adapter,
)
from app.workers import runner
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")

PAGE = "11111111-1111-4111-8111-111111111111"
DB = "22222222-2222-4222-8222-222222222222"
GONE = "33333333-3333-4333-8333-333333333333"
EDITED = datetime(2026, 12, 1, tzinfo=UTC)


class _StubNotion(HttpxNotionAdapter):
    def __init__(self) -> None:
        super().__init__()
        self.mode = "ok"
        self.page_title = "Graph algorithms notes"
        self.revoked: list[str] = []

    async def exchange_code(self, *, client_id: str, client_secret: str, redirect_uri: str, code: str) -> NotionToken:
        return NotionToken("notion-secret-token", "Study workspace")

    def _check(self) -> None:
        if self.mode == "revoked":
            raise ReauthRequiredError("Notion access was revoked. Reconnect.")
        if self.mode == "outage":
            raise ProviderUnavailableError("Notion returned 503. Try again later.")

    async def search(self, access_token: str) -> list[NotionItem]:
        self._check()
        return [
            NotionItem(PAGE, "page", self.page_title, "https://www.notion.so/graph-1111", EDITED),
            NotionItem(DB, "database", "Assignments", "https://www.notion.so/db-2222", EDITED),
        ]

    async def get_page(self, access_token: str, page_id: str) -> NotionItem:
        self._check()
        if page_id == GONE:
            raise ResourceGoneError(page_id)
        return NotionItem(PAGE, "page", self.page_title, "https://www.notion.so/graph-1111", EDITED)

    async def query_database(self, access_token: str, database_id: str) -> list[NotionItem]:
        self._check()
        due = datetime(2026, 12, 20, 17, tzinfo=UTC)
        return [
            NotionItem("44444444-4444-4444-8444-444444444441", "page", "Essay draft", None, EDITED, due),
            NotionItem("44444444-4444-4444-8444-444444444442", "page", "Problem set 3", None, EDITED),
        ]

    async def revoke(self, *, client_id: str, client_secret: str, access_token: str) -> None:
        self.revoked.append(access_token)


async def _import(api: AsyncClient, user: TestUser, body: dict[str, object]) -> dict[str, object]:
    res = await api.post("/api/v1/integrations/notion/import", json=body, headers=user.headers)
    assert res.status_code == 202, res.text
    job = (await api.get(f"/api/v1/jobs/{res.json()['job_id']}", headers=user.headers)).json()
    assert job["status"] == "succeeded", job
    result: dict[str, object] = job["result"]
    return result


async def test_notion_import_dedupe_failures_rls_and_disconnect(
    api: AsyncClient, users: tuple[TestUser, TestUser], monkeypatch: pytest.MonkeyPatch
) -> None:
    a, b = users
    settings = get_settings()
    monkeypatch.setattr(settings, "notion_oauth_client_id", "notion-client")
    monkeypatch.setattr(settings, "notion_oauth_client_secret", "notion-secret")
    monkeypatch.setattr(settings, "notion_oauth_redirect_uri", "http://test/api/v1/integrations/notion/callback")
    stub = _StubNotion()
    monkeypatch.setattr(runner, "get_notion_adapter", lambda: stub)
    transport: ASGITransport = api._transport  # type: ignore[assignment]
    fastapi_app: FastAPI = transport.app  # type: ignore[assignment]
    fastapi_app.dependency_overrides[get_notion_adapter] = lambda: stub
    pages = {"items": [{"id": PAGE, "kind": "page"}]}

    try:
        # The app works without Notion: import is refused cleanly before connecting.
        res = await api.post("/api/v1/integrations/notion/import", json=pages, headers=a.headers)
        assert res.status_code == 409

        conn = (await api.post("/api/v1/integrations/notion/connect", headers=a.headers)).json()
        assert "api.notion.com/v1/oauth/authorize" in conn["authorization_url"]
        cb = await api.get("/api/v1/integrations/notion/callback", params={"code": "c", "state": conn["state"]})
        assert cb.status_code == 200, cb.text
        assert cb.json()["external_account_id"] == "Study workspace"

        items = (await api.get("/api/v1/integrations/notion/items", headers=a.headers)).json()
        assert [(i["kind"], i["imported"]) for i in items] == [("page", False), ("database", False)]

        goal = (await api.post("/api/v1/goals", json={"title": "Algorithms"}, headers=a.headers)).json()
        b_goal = (await api.post("/api/v1/goals", json={"title": "B"}, headers=b.headers)).json()
        bad = [
            {"items": [{"id": "../../x", "kind": "page"}]},
            {"items": []},
            {"items": [{"id": PAGE, "kind": "block"}]},
        ]
        for body in bad:
            res = await api.post("/api/v1/integrations/notion/import", json=body, headers=a.headers)
            assert res.status_code == 422
        foreign = {**pages, "goal_id": b_goal["id"]}
        res = await api.post("/api/v1/integrations/notion/import", json=foreign, headers=a.headers)
        assert res.status_code == 404

        both = {
            "items": [{"id": PAGE, "kind": "page"}, {"id": DB, "kind": "database"}, {"id": GONE, "kind": "page"}],
            "goal_id": goal["id"],
        }
        first = await _import(api, a, both)
        assert (first["created"], first["updated"], first["unchanged"]) == (3, 0, 0)
        assert first["missing"] == [GONE]
        resources = (await api.get("/api/v1/resources", headers=a.headers)).json()["items"]
        page_res = next(r for r in resources if r["title"] == "Graph algorithms notes")
        assert page_res["url"] == "https://www.notion.so/graph-1111"
        tasks = (await api.get("/api/v1/tasks", params={"goal_id": goal["id"]}, headers=a.headers)).json()["items"]
        assert sorted(t["title"] for t in tasks) == ["Essay draft", "Problem set 3"]

        # Re-import is harmless; a renamed page updates in place; a deleted copy is recreated.
        again = await _import(api, a, both)
        assert (again["created"], again["updated"], again["unchanged"]) == (0, 0, 3)
        stub.page_title = "Graph algorithms notes v2"
        renamed = await _import(api, a, pages)
        assert renamed["updated"] == 1
        assert (await api.delete(f"/api/v1/resources/{page_res['id']}", headers=a.headers)).status_code == 204
        recreated = await _import(api, a, pages)
        assert recreated["created"] == 1
        items = (await api.get("/api/v1/integrations/notion/items", headers=a.headers)).json()
        assert [(i["kind"], i["imported"]) for i in items] == [("page", True), ("database", False)]

        # Outage: job reports error, existing copies untouched.
        stub.mode = "outage"
        assert (await _import(api, a, pages))["status"] == "error"
        assert (
            len((await api.get("/api/v1/tasks", params={"goal_id": goal["id"]}, headers=a.headers)).json()["items"])
            == 2
        )

        # Revoked: listing returns 409 and the state sticks.
        stub.mode = "revoked"
        res = await api.get("/api/v1/integrations/notion/items", headers=a.headers)
        assert res.status_code == 409
        listed = (await api.get("/api/v1/integrations", headers=a.headers)).json()["items"]
        assert next(i for i in listed if i["provider"] == "notion")["status"] == "reauthorization_required"

        db = await db_connect()
        try:
            async with db.transaction():
                await db.execute("select set_config('request.jwt.claim.sub', $1, true)", str(b.id))
                await db.execute("set local role authenticated")
                assert await db.fetchval("select count(*) from public.integration_imports") == 0
        finally:
            await db.close()

        disc = await api.post("/api/v1/integrations/notion/disconnect", headers=a.headers)
        assert disc.status_code == 200 and stub.revoked == ["notion-secret-token"]
        # Imported copies are the user's: they stay after disconnect.
        assert (
            len((await api.get("/api/v1/tasks", params={"goal_id": goal["id"]}, headers=a.headers)).json()["items"])
            == 2
        )
    finally:
        fastapi_app.dependency_overrides.clear()
