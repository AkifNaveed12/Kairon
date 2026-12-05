"""Phase 19 YouTube: search/metadata cache, dedupe, private/deleted, quota, enrichment, ownership, RLS.

Opt in: KAIRON_TEST_ENV=real
"""

from uuid import uuid4

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient

from app.core.config import get_settings
from app.modules.integrations.providers.errors import ProviderUnavailableError, ResourceGoneError
from app.modules.integrations.providers.youtube.adapter import (
    HttpxYouTubeAdapter,
    Kind,
    YouTubeMeta,
    get_youtube_adapter,
)
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


class _StubYouTube(HttpxYouTubeAdapter):
    def __init__(self, vid: str, gone: str) -> None:
        super().__init__()
        self.vid, self.gone = vid, gone
        self.calls = 0
        self.quota = False

    def _meta(self) -> YouTubeMeta:
        return YouTubeMeta("video", self.vid, "Dijkstra in 10 minutes", "CS Basics", None, 613)

    async def search(self, api_key: str, query: str, kind: Kind | None) -> list[YouTubeMeta]:
        self.calls += 1
        if self.quota:
            raise ProviderUnavailableError("YouTube's daily quota is used up. Try again tomorrow.")
        return [self._meta()]

    async def lookup(self, api_key: str, kind: Kind, external_id: str) -> YouTubeMeta:
        self.calls += 1
        if self.quota:
            raise ProviderUnavailableError("YouTube's daily quota is used up. Try again tomorrow.")
        if external_id == self.gone:
            raise ResourceGoneError(external_id)
        return self._meta()


async def test_youtube_cache_dedupe_failures_enrich_and_rls(
    api: AsyncClient, users: tuple[TestUser, TestUser], monkeypatch: pytest.MonkeyPatch
) -> None:
    a, b = users
    # Unique ids per run: the cache is shared across users and runs.
    vid, gone = uuid4().hex[:11], uuid4().hex[:11]
    stub = _StubYouTube(vid, gone)
    transport: ASGITransport = api._transport  # type: ignore[assignment]
    fastapi_app: FastAPI = transport.app  # type: ignore[assignment]
    fastapi_app.dependency_overrides[get_youtube_adapter] = lambda: stub
    settings = get_settings()
    url = f"https://youtu.be/{vid}"
    query = {"q": f"dijkstra {vid}"}

    try:
        monkeypatch.setattr(settings, "youtube_api_key", "")
        res = await api.get("/api/v1/integrations/youtube/search", params=query, headers=a.headers)
        assert res.status_code == 503 and res.json()["error"]["code"] == "INTEGRATION_NOT_CONFIGURED"
        monkeypatch.setattr(settings, "youtube_api_key", "test-key")
        listed = (await api.get("/api/v1/integrations", headers=a.headers)).json()["items"]
        assert next(i for i in listed if i["provider"] == "youtube")["status"] == "connected"

        # Search hits YouTube once, then the cache.
        s1 = await api.get("/api/v1/integrations/youtube/search", params=query, headers=a.headers)
        assert s1.status_code == 200, s1.text
        assert s1.json()[0]["duration_seconds"] == 613 and s1.json()[0]["saved_resource_id"] is None
        await api.get("/api/v1/integrations/youtube/search", params=query, headers=a.headers)
        assert stub.calls == 1

        # SSRF guard / invalid input never reaches YouTube.
        for bad in ("http://169.254.169.254/latest", f"https://youtube.com.evil.example/watch?v={vid}"):
            res = await api.post("/api/v1/integrations/youtube/resources", json={"url": bad}, headers=a.headers)
            assert res.status_code == 422
        assert stub.calls == 1

        goal = (await api.post("/api/v1/goals", json={"title": "Graphs"}, headers=a.headers)).json()
        body = {"url": url, "goal_id": goal["id"]}
        first = await api.post("/api/v1/integrations/youtube/resources", json=body, headers=a.headers)
        assert first.status_code == 201, first.text
        res_json = first.json()
        assert (res_json["title"], res_json["type"]) == ("Dijkstra in 10 minutes", "video")
        assert res_json["metadata"]["youtube"]["duration_seconds"] == 613 and res_json["progress_percent"] == 0
        dup = await api.post(
            "/api/v1/integrations/youtube/resources",
            json={"url": f"https://www.youtube.com/watch?v={vid}"},
            headers=a.headers,
        )
        assert dup.status_code == 200 and dup.json()["id"] == res_json["id"]
        assert stub.calls == 2  # metadata fetched once, then cached
        s2 = (await api.get("/api/v1/integrations/youtube/search", params=query, headers=a.headers)).json()
        assert s2[0]["saved_resource_id"] == res_json["id"]
        # B has not saved it.
        s3 = (await api.get("/api/v1/integrations/youtube/search", params=query, headers=b.headers)).json()
        assert s3[0]["saved_resource_id"] is None

        # Private/deleted: 404, and the miss is cached too.
        for _ in range(2):
            res = await api.get(
                "/api/v1/integrations/youtube/metadata", params={"url": f"https://youtu.be/{gone}"}, headers=a.headers
            )
            assert res.status_code == 404 and res.json()["error"]["code"] == "YOUTUBE_NOT_FOUND"
        assert stub.calls == 3

        # Quota: uncached lookups fail cleanly; cached data is still served.
        stub.quota = True
        other = f"https://youtu.be/{uuid4().hex[:11]}"
        res = await api.get("/api/v1/integrations/youtube/metadata", params={"url": other}, headers=a.headers)
        assert res.status_code == 503 and res.json()["error"]["code"] == "PROVIDER_UNAVAILABLE"
        assert (
            await api.get("/api/v1/integrations/youtube/metadata", params={"url": url}, headers=a.headers)
        ).status_code == 200
        stub.quota = False

        # Enrich a plain link: default host title replaced, custom title kept, other users get 404.
        plain = (await api.post("/api/v1/resources", json={"url": url}, headers=a.headers)).json()
        assert plain["title"] == "youtu.be"
        enriched = await api.post(f"/api/v1/integrations/youtube/resources/{plain['id']}/enrich", headers=a.headers)
        assert enriched.status_code == 200, enriched.text
        assert (enriched.json()["title"], enriched.json()["type"]) == ("Dijkstra in 10 minutes", "video")
        named = (
            await api.post("/api/v1/resources", json={"url": url, "title": "Watch before exam"}, headers=a.headers)
        ).json()
        kept = (
            await api.post(f"/api/v1/integrations/youtube/resources/{named['id']}/enrich", headers=a.headers)
        ).json()
        assert kept["title"] == "Watch before exam"
        res = await api.post(f"/api/v1/integrations/youtube/resources/{named['id']}/enrich", headers=b.headers)
        assert res.status_code == 404
        site = (await api.post("/api/v1/resources", json={"url": "https://docs.python.org"}, headers=a.headers)).json()
        res = await api.post(f"/api/v1/integrations/youtube/resources/{site['id']}/enrich", headers=a.headers)
        assert res.status_code == 422

        db = await db_connect()
        try:
            async with db.transaction():
                await db.execute("select set_config('request.jwt.claim.sub', $1, true)", str(a.id))
                await db.execute("set local role authenticated")
                assert await db.fetchval("select count(*) from public.youtube_cache") == 0
        finally:
            await db.execute(
                "delete from public.youtube_cache where key like $1 or key like $2", f"%{vid}%", f"%{gone}%"
            )
            await db.close()
    finally:
        fastapi_app.dependency_overrides.clear()
