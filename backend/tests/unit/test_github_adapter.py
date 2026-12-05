"""Phase 16: GitHub HTTP failures map to the shared provider errors; commits normalize to one-line evidence."""

from datetime import UTC, datetime

import httpx
import pytest

from app.modules.integrations.providers.errors import ProviderUnavailableError, ReauthRequiredError, ResourceGoneError
from app.modules.integrations.providers.github.adapter import GITHUB_SCOPE, HttpxGitHubAdapter


def _adapter(status: int, body: object = None, headers: dict[str, str] | None = None) -> HttpxGitHubAdapter:
    return HttpxGitHubAdapter(httpx.MockTransport(lambda _: httpx.Response(status, json=body, headers=headers)))


@pytest.mark.parametrize(
    ("status", "headers", "error"),
    [
        (401, None, ReauthRequiredError),
        (403, {"x-ratelimit-remaining": "0"}, ProviderUnavailableError),
        (429, None, ProviderUnavailableError),
        (404, None, ResourceGoneError),
        (502, None, ProviderUnavailableError),
    ],
)
async def test_status_mapping(status: int, headers: dict[str, str] | None, error: type[Exception]) -> None:
    with pytest.raises(error):
        await _adapter(status, {}, headers).list_commits("t", repo="me/repo", author="me", since=None)


async def test_network_failure_is_provider_unavailable() -> None:
    def boom(_: httpx.Request) -> httpx.Response:
        raise httpx.ConnectError("down")

    with pytest.raises(ProviderUnavailableError):
        await HttpxGitHubAdapter(httpx.MockTransport(boom)).list_repos("t")


async def test_commits_keep_first_message_line_and_skip_undated() -> None:
    rows = [
        {
            "sha": "a1",
            "html_url": "https://github.com/me/r/commit/a1",
            "commit": {"message": "Add parser\n\nlong body", "author": {"date": "2026-12-01T10:00:00Z"}},
        },
        {"sha": "b2", "commit": {"message": "no date", "author": {}}},
    ]
    commits = await _adapter(200, rows).list_commits(
        "t", repo="me/r", author="me", since=datetime(2026, 11, 1, tzinfo=UTC)
    )
    assert [(c.sha, c.message) for c in commits] == [("a1", "Add parser")]
    assert commits[0].committed_at == datetime(2026, 12, 1, 10, tzinfo=UTC)


def test_authorize_url_requests_read_only_scope_with_pkce() -> None:
    url = HttpxGitHubAdapter().build_authorize_url(
        client_id="cid", redirect_uri="https://x/cb", state="s", code_challenge="c"
    )
    assert "scope=read%3Auser" in url and GITHUB_SCOPE == "read:user"
    assert "code_challenge_method=S256" in url and "repo" not in url.split("scope=")[1].split("&")[0]
