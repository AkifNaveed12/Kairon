"""Phase 18: Notion objects normalize to sanitized plain-text items; HTTP failures map to shared provider errors."""

from datetime import UTC, datetime
from typing import Any

import httpx
import pytest

from app.modules.integrations.providers.errors import ProviderUnavailableError, ReauthRequiredError, ResourceGoneError
from app.modules.integrations.providers.notion.adapter import HttpxNotionAdapter, clean_text

PAGE_ID = "0f3c1a2b-0000-4000-8000-000000000001"


def _page(title: list[dict[str, Any]], **extra: Any) -> dict[str, Any]:
    return {
        "object": "page",
        "id": PAGE_ID,
        "url": "https://www.notion.so/Algo-notes-0f3c",
        "last_edited_time": "2026-12-01T10:00:00.000Z",
        "properties": {"Name": {"type": "title", "title": title}, **extra},
        "parent": {"type": "workspace"},
    }


def _adapter(status: int, body: Any = None) -> HttpxNotionAdapter:
    return HttpxNotionAdapter(httpx.MockTransport(lambda _: httpx.Response(status, json=body)))


def test_clean_text_strips_control_chars_and_caps_length() -> None:
    assert clean_text("  Graphs\x00 and\n\n trees\x7f ") == "Graphs and trees"
    assert len(clean_text("x" * 500)) == 200


async def test_page_title_date_and_unsafe_url() -> None:
    raw = _page(
        [{"plain_text": "Algo "}, {"plain_text": "notes\x07"}],
        Due={"type": "date", "date": {"start": "2026-12-20"}},
    )
    raw["url"] = "javascript:alert(1)"
    item = await _adapter(200, raw).get_page("t", PAGE_ID)
    assert (item.title, item.kind, item.url) == ("Algo notes", "page", None)
    assert item.due == datetime(2026, 12, 20) and item.edited_at == datetime(2026, 12, 1, 10, tzinfo=UTC)


async def test_untitled_and_malformed_rows() -> None:
    rows = {"results": [_page([]), {"object": "page"}, "junk", {**_page([{"plain_text": "Old"}]), "archived": True}]}
    items = await _adapter(200, rows).query_database("t", PAGE_ID)
    assert [i.title for i in items] == ["Untitled page"]


async def test_search_lists_top_level_items_only() -> None:
    row = {**_page([{"plain_text": "Row"}]), "parent": {"type": "database_id"}}
    db = {"object": "database", "id": "db-1" * 8, "title": [{"plain_text": "Reading list"}], "parent": {}}
    items = await _adapter(200, {"results": [_page([{"plain_text": "Notes"}]), row, db]}).search("t")
    assert [(i.kind, i.title) for i in items] == [("page", "Notes"), ("database", "Reading list")]


@pytest.mark.parametrize(
    ("status", "error"),
    [
        (401, ReauthRequiredError),
        (403, ResourceGoneError),
        (404, ResourceGoneError),
        (429, ProviderUnavailableError),
        (502, ProviderUnavailableError),
    ],
)
async def test_status_mapping(status: int, error: type[Exception]) -> None:
    with pytest.raises(error):
        await _adapter(status, {}).get_page("t", PAGE_ID)


def test_authorize_url_has_no_scopes_and_owner_user() -> None:
    url = HttpxNotionAdapter().build_authorize_url(client_id="cid", redirect_uri="https://x/cb", state="s")
    assert url.startswith("https://api.notion.com/v1/oauth/authorize?") and "owner=user" in url and "scope" not in url
