"""Notion REST adapter (planning.md §33). Access is limited to the pages the user picks on Notion's consent screen."""

import base64
import re
from dataclasses import dataclass
from datetime import datetime
from typing import Any, Literal, Protocol
from urllib.parse import urlencode

import httpx

from app.modules.integrations.providers.errors import (
    ProviderUnavailableError,
    ReauthRequiredError,
    ResourceGoneError,
)

_API = "https://api.notion.com/v1"
_VERSION = "2022-06-28"
_MAX_ROWS = 100  # shortcut: first 100 rows per database; page through next_cursor if users import bigger tables
_CONTROL = re.compile(r"[\x00-\x08\x0b-\x1f\x7f]")

Kind = Literal["page", "database"]


@dataclass(frozen=True)
class NotionToken:
    access_token: str
    workspace: str


@dataclass(frozen=True)
class NotionItem:
    id: str
    kind: Kind
    title: str
    url: str | None
    edited_at: datetime | None
    due: datetime | None = None  # database rows: first date property


class NotionPort(Protocol):
    def build_authorize_url(self, *, client_id: str, redirect_uri: str, state: str) -> str: ...

    async def exchange_code(
        self, *, client_id: str, client_secret: str, redirect_uri: str, code: str
    ) -> NotionToken: ...

    async def search(self, access_token: str) -> list[NotionItem]: ...

    async def get_page(self, access_token: str, page_id: str) -> NotionItem: ...

    async def query_database(self, access_token: str, database_id: str) -> list[NotionItem]: ...

    async def revoke(self, *, client_id: str, client_secret: str, access_token: str) -> None: ...


def clean_text(raw: str, limit: int = 200) -> str:
    """Plain text only: drop control characters, collapse whitespace, cap length."""
    return " ".join(_CONTROL.sub(" ", raw).split())[:limit]


def _when(raw: Any) -> datetime | None:
    try:
        return datetime.fromisoformat(raw.replace("Z", "+00:00")) if isinstance(raw, str) and raw else None
    except ValueError:
        return None


def _rich(parts: Any) -> str:
    if not isinstance(parts, list):
        return ""
    return "".join(str(p.get("plain_text", "")) for p in parts if isinstance(p, dict))


def _item(obj: dict[str, Any]) -> NotionItem | None:
    kind = obj.get("object")
    if kind not in ("page", "database") or not obj.get("id"):
        return None
    raw = obj.get("properties")
    props = [p for p in (raw.values() if isinstance(raw, dict) else []) if isinstance(p, dict)]
    if kind == "database":
        title = _rich(obj.get("title"))
    else:
        title = next((_rich(p.get("title")) for p in props if p.get("type") == "title"), "")
    due = next((_when(p["date"].get("start")) for p in props if p.get("type") == "date" and p.get("date")), None)
    url = obj.get("url")
    return NotionItem(
        id=str(obj["id"]),
        kind=kind,
        title=clean_text(title) or ("Untitled database" if kind == "database" else "Untitled page"),
        url=url if isinstance(url, str) and url.startswith("https://") else None,
        edited_at=_when(obj.get("last_edited_time")),
        due=due,
    )


class HttpxNotionAdapter:
    def __init__(self, transport: httpx.AsyncBaseTransport | None = None) -> None:
        self._transport = transport

    def _client(self) -> httpx.AsyncClient:
        return httpx.AsyncClient(timeout=10, transport=self._transport)

    @staticmethod
    def _basic(client_id: str, client_secret: str) -> dict[str, str]:
        return {"Authorization": "Basic " + base64.b64encode(f"{client_id}:{client_secret}".encode()).decode()}

    async def _call(self, method: str, path: str, token: str, body: dict[str, Any] | None = None) -> Any:
        headers = {"Authorization": f"Bearer {token}", "Notion-Version": _VERSION}
        try:
            async with self._client() as client:
                r = await client.request(method, f"{_API}{path}", json=body, headers=headers)
        except httpx.HTTPError as exc:
            raise ProviderUnavailableError("Notion is unreachable right now.") from exc
        if r.status_code == 401:
            raise ReauthRequiredError("Notion access was revoked. Reconnect.")
        if r.status_code in (403, 404):  # unshared, deleted or never granted
            raise ResourceGoneError(path)
        if r.status_code >= 400:
            raise ProviderUnavailableError(f"Notion returned {r.status_code}. Try again later.")
        try:
            return r.json()
        except ValueError as exc:
            raise ProviderUnavailableError("Notion sent an unreadable response.") from exc

    def build_authorize_url(self, *, client_id: str, redirect_uri: str, state: str) -> str:
        query = {"client_id": client_id, "redirect_uri": redirect_uri, "response_type": "code", "owner": "user"}
        return f"{_API}/oauth/authorize?{urlencode({**query, 'state': state})}"

    async def exchange_code(self, *, client_id: str, client_secret: str, redirect_uri: str, code: str) -> NotionToken:
        body = {"grant_type": "authorization_code", "code": code, "redirect_uri": redirect_uri}
        try:
            async with self._client() as client:
                r = await client.post(f"{_API}/oauth/token", json=body, headers=self._basic(client_id, client_secret))
        except httpx.HTTPError as exc:
            raise ProviderUnavailableError("Notion is unreachable right now.") from exc
        data = r.json() if r.headers.get("content-type", "").startswith("application/json") else {}
        if r.status_code >= 400 or not data.get("access_token"):
            raise ReauthRequiredError("Notion didn't accept the authorization. Try connecting again.")
        return NotionToken(str(data["access_token"]), clean_text(str(data.get("workspace_name") or "Notion"), 160))

    async def search(self, access_token: str) -> list[NotionItem]:
        # shortcut: first 100 shared items by last edit; page through next_cursor if workspaces share more.
        body = {"page_size": 100, "sort": {"direction": "descending", "timestamp": "last_edited_time"}}
        data = await self._call("POST", "/search", access_token, body)
        rows = data.get("results", []) if isinstance(data, dict) else []
        # Database rows are pages too; list only top-level pages and databases.
        top = [r for r in rows if isinstance(r, dict) and (r.get("parent") or {}).get("type") != "database_id"]
        return [i for r in top if (i := _item(r)) is not None]

    async def get_page(self, access_token: str, page_id: str) -> NotionItem:
        item = _item(await self._call("GET", f"/pages/{page_id}", access_token))
        if item is None or item.kind != "page":
            raise ResourceGoneError(page_id)
        return item

    async def query_database(self, access_token: str, database_id: str) -> list[NotionItem]:
        data = await self._call("POST", f"/databases/{database_id}/query", access_token, {"page_size": _MAX_ROWS})
        rows = data.get("results", []) if isinstance(data, dict) else []
        return [i for r in rows if isinstance(r, dict) and not r.get("archived") and (i := _item(r)) is not None]

    async def revoke(self, *, client_id: str, client_secret: str, access_token: str) -> None:
        try:
            async with self._client() as client:
                await client.post(
                    f"{_API}/oauth/revoke", json={"token": access_token}, headers=self._basic(client_id, client_secret)
                )
        except httpx.HTTPError:
            pass  # best effort: the local token is deleted either way


def get_notion_adapter() -> NotionPort:
    return HttpxNotionAdapter()
