"""GitHub REST adapter (planning.md §31). Read-only `read:user` scope: public repositories and commits only."""

from dataclasses import dataclass
from datetime import datetime
from typing import Any, Protocol
from urllib.parse import quote, urlencode

import httpx

from app.modules.integrations.providers.errors import (
    ProviderUnavailableError,
    ReauthRequiredError,
    ResourceGoneError,
)

GITHUB_SCOPE = "read:user"
_AUTHORIZE = "https://github.com/login/oauth/authorize"
_TOKEN = "https://github.com/login/oauth/access_token"  # noqa: S105 — endpoint, not a secret
_API = "https://api.github.com"
_MAX_COMMIT_PAGES = 3  # 300 commits per repo per sync; the cursor picks up the rest next time


@dataclass(frozen=True)
class GitHubToken:
    access_token: str
    scopes: list[str]
    login: str


@dataclass(frozen=True)
class GitHubRepo:
    full_name: str
    private: bool
    pushed_at: datetime | None


@dataclass(frozen=True)
class GitHubCommit:
    sha: str
    message: str
    committed_at: datetime
    url: str


class GitHubPort(Protocol):
    def build_authorize_url(self, *, client_id: str, redirect_uri: str, state: str, code_challenge: str) -> str: ...

    async def exchange_code(
        self, *, client_id: str, client_secret: str, redirect_uri: str, code: str, code_verifier: str
    ) -> GitHubToken: ...

    async def list_repos(self, access_token: str) -> list[GitHubRepo]: ...

    async def list_commits(
        self, access_token: str, *, repo: str, author: str, since: datetime | None
    ) -> list[GitHubCommit]: ...

    async def revoke(self, *, client_id: str, client_secret: str, access_token: str) -> None: ...


def _when(raw: Any) -> datetime | None:
    return datetime.fromisoformat(raw.replace("Z", "+00:00")) if isinstance(raw, str) and raw else None


class HttpxGitHubAdapter:
    def __init__(self, transport: httpx.AsyncBaseTransport | None = None) -> None:
        self._transport = transport

    def _client(self) -> httpx.AsyncClient:
        return httpx.AsyncClient(timeout=10, transport=self._transport)

    async def _get(self, token: str, path: str, params: dict[str, Any] | None = None) -> Any:
        headers = {
            "Authorization": f"Bearer {token}",
            "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28",
        }
        try:
            async with self._client() as client:
                r = await client.get(f"{_API}{path}", params=params, headers=headers)
        except httpx.HTTPError as exc:
            raise ProviderUnavailableError("GitHub is unreachable right now.") from exc
        if r.status_code == 401:
            raise ReauthRequiredError("GitHub access was revoked. Reconnect.")
        if r.status_code in (403, 429) and (r.headers.get("x-ratelimit-remaining") == "0" or r.status_code == 429):
            raise ProviderUnavailableError("GitHub rate limit reached. Try again later.")
        if r.status_code in (404, 451) or (r.status_code == 409 and "empty" in r.text.lower()):
            raise ResourceGoneError(path)
        if r.status_code >= 400:
            raise ProviderUnavailableError(f"GitHub returned {r.status_code}.")
        return r.json()

    def build_authorize_url(self, *, client_id: str, redirect_uri: str, state: str, code_challenge: str) -> str:
        query = {
            "client_id": client_id,
            "redirect_uri": redirect_uri,
            "scope": GITHUB_SCOPE,
            "state": state,
            "code_challenge": code_challenge,
            "code_challenge_method": "S256",
            "allow_signup": "false",
        }
        return f"{_AUTHORIZE}?{urlencode(query)}"

    async def exchange_code(
        self, *, client_id: str, client_secret: str, redirect_uri: str, code: str, code_verifier: str
    ) -> GitHubToken:
        data = {
            "client_id": client_id,
            "client_secret": client_secret,
            "code": code,
            "redirect_uri": redirect_uri,
            "code_verifier": code_verifier,
        }
        try:
            async with self._client() as client:
                r = await client.post(_TOKEN, data=data, headers={"Accept": "application/json"})
        except httpx.HTTPError as exc:
            raise ProviderUnavailableError("GitHub is unreachable right now.") from exc
        body = r.json() if r.headers.get("content-type", "").startswith("application/json") else {}
        token = body.get("access_token")
        if r.status_code >= 400 or not token:
            raise ReauthRequiredError("GitHub didn't accept the authorization. Try connecting again.")
        user = await self._get(token, "/user")
        scopes = [s for s in str(body.get("scope", "")).split(",") if s]
        return GitHubToken(access_token=token, scopes=scopes or [GITHUB_SCOPE], login=str(user["login"]))

    async def list_repos(self, access_token: str) -> list[GitHubRepo]:
        # shortcut: first 100 repos by recent push; add paging if someone links older repos.
        rows = await self._get(
            access_token, "/user/repos", {"per_page": 100, "sort": "pushed", "affiliation": "owner,collaborator"}
        )
        return [GitHubRepo(str(r["full_name"]), bool(r.get("private")), _when(r.get("pushed_at"))) for r in rows]

    async def list_commits(
        self, access_token: str, *, repo: str, author: str, since: datetime | None
    ) -> list[GitHubCommit]:
        out: list[GitHubCommit] = []
        for page in range(1, _MAX_COMMIT_PAGES + 1):
            params: dict[str, Any] = {"author": author, "per_page": 100, "page": page}
            if since is not None:
                params["since"] = since.isoformat()
            rows = await self._get(access_token, f"/repos/{quote(repo, safe='/')}/commits", params)
            for c in rows:
                commit = c.get("commit") or {}
                stamp = (commit.get("author") or {}).get("date") or (commit.get("committer") or {}).get("date")
                when = _when(stamp)
                if when is None:
                    continue
                message = (str(commit.get("message") or "").strip().splitlines() or [""])[0][:200]
                out.append(GitHubCommit(str(c["sha"]), message, when, str(c.get("html_url", ""))))
            if len(rows) < 100:
                break
        return out

    async def revoke(self, *, client_id: str, client_secret: str, access_token: str) -> None:
        try:
            async with self._client() as client:
                await client.request(
                    "DELETE",
                    f"{_API}/applications/{client_id}/grant",
                    auth=(client_id, client_secret),
                    json={"access_token": access_token},
                    headers={"Accept": "application/vnd.github+json"},
                )
        except httpx.HTTPError:
            pass  # best effort: tokens are deleted locally either way


def get_github_adapter() -> GitHubPort:
    return HttpxGitHubAdapter()
