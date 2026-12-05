"""Phase 16 GitHub: OAuth, repo→goal links, deduped commit sync, deleted repo, rate limit, revocation, RLS.

Opt in: KAIRON_TEST_ENV=real
"""

from datetime import UTC, datetime, timedelta

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient

from app.core.config import get_settings
from app.modules.integrations.providers.errors import ProviderUnavailableError, ReauthRequiredError, ResourceGoneError
from app.modules.integrations.providers.github.adapter import (
    GitHubCommit,
    GitHubRepo,
    GitHubToken,
    HttpxGitHubAdapter,
    get_github_adapter,
)
from app.workers import runner
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


class _StubGitHub(HttpxGitHubAdapter):
    def __init__(self) -> None:
        super().__init__()
        self.mode = "ok"
        self.revoked: list[str] = []

    async def exchange_code(
        self, *, client_id: str, client_secret: str, redirect_uri: str, code: str, code_verifier: str
    ) -> GitHubToken:
        assert code_verifier  # PKCE verifier travels inside the signed state
        return GitHubToken(access_token="gh-access-secret", scopes=["read:user"], login="octo")

    async def list_repos(self, access_token: str) -> list[GitHubRepo]:
        if self.mode == "revoked":
            raise ReauthRequiredError("GitHub access was revoked. Reconnect.")
        return [GitHubRepo("octo/kairon", False, None), GitHubRepo("octo/old", False, None)]

    async def list_commits(
        self, access_token: str, *, repo: str, author: str, since: datetime | None
    ) -> list[GitHubCommit]:
        assert author == "octo"
        if self.mode == "rate_limited":
            raise ProviderUnavailableError("GitHub rate limit reached. Try again later.")
        if self.mode == "revoked":
            raise ReauthRequiredError("GitHub access was revoked. Reconnect.")
        if repo == "octo/old":
            raise ResourceGoneError(repo)
        now = datetime.now(UTC)
        return [
            GitHubCommit("sha1", "Add parser", now - timedelta(hours=2), "https://github.com/octo/kairon/commit/sha1"),
            GitHubCommit("sha2", "Fix tests", now - timedelta(hours=1), "https://github.com/octo/kairon/commit/sha2"),
        ]

    async def revoke(self, *, client_id: str, client_secret: str, access_token: str) -> None:
        self.revoked.append(access_token)


async def test_github_connect_link_sync_dedupe_failures_and_rls(
    api: AsyncClient, users: tuple[TestUser, TestUser], monkeypatch: pytest.MonkeyPatch
) -> None:
    a, b = users
    settings = get_settings()
    monkeypatch.setattr(settings, "github_oauth_client_id", "gh-client")
    monkeypatch.setattr(settings, "github_oauth_client_secret", "gh-secret")
    monkeypatch.setattr(settings, "github_oauth_redirect_uri", "http://test/api/v1/integrations/github/callback")
    stub = _StubGitHub()
    monkeypatch.setattr(runner, "get_github_adapter", lambda: stub)
    transport: ASGITransport = api._transport  # type: ignore[assignment]
    fastapi_app: FastAPI = transport.app  # type: ignore[assignment]
    fastapi_app.dependency_overrides[get_github_adapter] = lambda: stub

    try:
        # Not connected yet: sync is refused, nothing is queued.
        assert (await api.post("/api/v1/integrations/github/sync", headers=a.headers)).status_code == 409

        conn = await api.post("/api/v1/integrations/github/connect", headers=a.headers)
        assert conn.status_code == 200, conn.text
        assert "scope=read%3Auser" in conn.json()["authorization_url"]
        bad = await api.get("/api/v1/integrations/github/callback", params={"code": "c", "state": "forged.state.x"})
        assert bad.status_code == 400
        cb = await api.get("/api/v1/integrations/github/callback", params={"code": "c", "state": conn.json()["state"]})
        assert cb.status_code == 200, cb.text
        assert cb.json()["external_account_id"] == "octo"
        # State is single-use.
        replay = await api.get(
            "/api/v1/integrations/github/callback", params={"code": "c", "state": conn.json()["state"]}
        )
        assert replay.status_code == 400

        repos = await api.get("/api/v1/integrations/github/repos", headers=a.headers)
        assert [r["full_name"] for r in repos.json()] == ["octo/kairon", "octo/old"]

        goal = (await api.post("/api/v1/goals", json={"title": "Ship Kairon"}, headers=a.headers)).json()
        b_goal = (await api.post("/api/v1/goals", json={"title": "B goal"}, headers=b.headers)).json()
        links = {"goal_id": goal["id"], "repos": ["octo/kairon", "octo/old", "octo/kairon"]}
        put = await api.put("/api/v1/integrations/github/links", json=links, headers=a.headers)
        assert put.status_code == 200, put.text
        assert [link["repo_full_name"] for link in put.json()] == ["octo/kairon", "octo/old"]
        # Another user's goal looks missing; malformed repo names are rejected.
        foreign = {"goal_id": b_goal["id"], "repos": ["octo/kairon"]}
        assert (await api.put("/api/v1/integrations/github/links", json=foreign, headers=a.headers)).status_code == 404
        bad_name = {"goal_id": goal["id"], "repos": ["../../etc"]}
        assert (await api.put("/api/v1/integrations/github/links", json=bad_name, headers=a.headers)).status_code == 422

        # Sync job imports 2 commits; deleted repo is reported, not fatal.
        sync = await api.post("/api/v1/integrations/github/sync", headers=a.headers)
        assert sync.status_code == 202, sync.text
        job = (await api.get(f"/api/v1/jobs/{sync.json()['job_id']}", headers=a.headers)).json()
        assert job["status"] == "succeeded", job
        assert job["result"]["imported"] == 2 and job["result"]["missing_repos"] == ["octo/old"]

        # Re-sync sees the same commits: duplicates are dropped by provider id.
        again = await api.post("/api/v1/integrations/github/sync", headers=a.headers)
        job2 = (await api.get(f"/api/v1/jobs/{again.json()['job_id']}", headers=a.headers)).json()
        assert job2["result"]["imported"] == 0

        act = (
            await api.get("/api/v1/integrations/github/activity", params={"goal_id": goal["id"]}, headers=a.headers)
        ).json()
        assert act["commit_count"] == 2 and act["repos"] == ["octo/kairon"]
        assert act["recent"][0]["message"] == "Fix tests"
        assert (await api.get("/api/v1/integrations/github/activity", headers=b.headers)).json()["commit_count"] == 0

        # Rate limit: status error, evidence kept, app keeps working.
        stub.mode = "rate_limited"
        rl = await api.post("/api/v1/integrations/github/sync", headers=a.headers)
        rl_job = (await api.get(f"/api/v1/jobs/{rl.json()['job_id']}", headers=a.headers)).json()
        assert rl_job["result"]["status"] == "error"
        listed = (await api.get("/api/v1/integrations", headers=a.headers)).json()["items"]
        gh = next(i for i in listed if i["provider"] == "github")
        assert gh["status"] == "error" and "rate limit" in gh["last_error"]

        # Revoked: repos call surfaces 409 and persists reauthorization_required.
        stub.mode = "revoked"
        rev = await api.get("/api/v1/integrations/github/repos", headers=a.headers)
        assert rev.status_code == 409 and rev.json()["error"]["code"] == "REAUTHORIZATION_REQUIRED"
        listed = (await api.get("/api/v1/integrations", headers=a.headers)).json()["items"]
        assert next(i for i in listed if i["provider"] == "github")["status"] == "reauthorization_required"

        # RLS: B cannot see A's links or commit evidence; tokens never reachable from the client role.
        db = await db_connect()
        try:
            async with db.transaction():
                await db.execute("select set_config('request.jwt.claim.sub', $1, true)", str(b.id))
                await db.execute("set local role authenticated")
                assert await db.fetchval("select count(*) from public.github_repo_links") == 0
                assert await db.fetchval("select count(*) from public.activity_records where provider='github'") == 0
                assert await db.fetchval("select count(*) from public.integration_tokens") == 0
        finally:
            await db.close()

        # Disconnect revokes the grant, wipes tokens and links, keeps past evidence.
        disc = await api.post("/api/v1/integrations/github/disconnect", headers=a.headers)
        assert disc.status_code == 200 and stub.revoked == ["gh-access-secret"]
        assert (await api.get("/api/v1/integrations/github/links", headers=a.headers)).json() == []
        db = await db_connect()
        try:
            assert await db.fetchval("select count(*) from public.integration_tokens where user_id=$1", a.id) == 0
            assert (
                await db.fetchval(
                    "select count(*) from public.activity_records where user_id=$1 and provider='github'", a.id
                )
                == 2
            )
        finally:
            await db.close()
    finally:
        fastapi_app.dependency_overrides.clear()
