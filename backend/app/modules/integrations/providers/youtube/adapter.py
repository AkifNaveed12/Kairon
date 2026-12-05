"""YouTube Data API v3 adapter (planning.md §34). Only ever calls googleapis.com with validated ids (SSRF guard)."""

import re
from dataclasses import asdict, dataclass
from typing import Any, Literal, Protocol
from urllib.parse import parse_qs, urlsplit

import httpx

from app.modules.integrations.providers.errors import ProviderUnavailableError, ResourceGoneError
from app.modules.integrations.providers.notion.adapter import clean_text

_API = "https://www.googleapis.com/youtube/v3"
_HOSTS = {"youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com", "youtu.be"}
_VIDEO_ID = re.compile(r"^[A-Za-z0-9_-]{11}$")
_PLAYLIST_ID = re.compile(r"^[A-Za-z0-9_-]{10,64}$")
_DURATION = re.compile(r"^P(?:(\d+)D)?T?(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$")

Kind = Literal["video", "playlist"]


@dataclass(frozen=True)
class YouTubeMeta:
    kind: Kind
    id: str
    title: str
    channel: str
    thumbnail_url: str | None = None
    duration_seconds: int | None = None  # videos
    item_count: int | None = None  # playlists

    @property
    def url(self) -> str:
        if self.kind == "video":
            return f"https://www.youtube.com/watch?v={self.id}"
        return f"https://www.youtube.com/playlist?list={self.id}"

    def to_json(self) -> dict[str, Any]:
        return asdict(self)


def parse_youtube_url(raw: str) -> tuple[Kind, str] | None:
    """(kind, id) for a YouTube video or playlist link; None for anything else. Never fetches the URL."""
    try:
        parts = urlsplit(raw.strip())
    except ValueError:
        return None
    host = (parts.hostname or "").lower()
    if parts.scheme not in ("http", "https") or host not in _HOSTS or parts.username or parts.port not in (None, 443):
        return None
    query = parse_qs(parts.query)
    segments = [s for s in parts.path.split("/") if s]
    video: str | None = None
    if host == "youtu.be":
        video = segments[0] if segments else None
    elif segments[:1] == ["watch"]:
        video = (query.get("v") or [""])[0]
    elif len(segments) >= 2 and segments[0] in ("shorts", "embed", "live", "v"):
        video = segments[1]
    if video and _VIDEO_ID.match(video):
        return "video", video
    playlist = (query.get("list") or [""])[0]
    if playlist and _PLAYLIST_ID.match(playlist):
        return "playlist", playlist
    return None


def duration_seconds(iso: str | None) -> int | None:
    m = _DURATION.match(iso or "")
    if not m or not any(m.groups()):
        return None
    d, h, mi, s = (int(g or 0) for g in m.groups())
    return ((d * 24 + h) * 60 + mi) * 60 + s


class YouTubePort(Protocol):
    async def search(self, api_key: str, query: str, kind: Kind | None) -> list[YouTubeMeta]: ...

    async def lookup(self, api_key: str, kind: Kind, external_id: str) -> YouTubeMeta: ...


def _thumb(snippet: dict[str, Any]) -> str | None:
    thumbs = snippet.get("thumbnails") or {}
    for size in ("medium", "high", "default"):
        url = (thumbs.get(size) or {}).get("url")
        if isinstance(url, str) and url.startswith("https://i.ytimg.com/"):
            return url
    return None


def _meta(kind: Kind, external_id: str, item: dict[str, Any]) -> YouTubeMeta:
    snippet = item.get("snippet") or {}
    details = item.get("contentDetails") or {}
    count = details.get("itemCount")
    return YouTubeMeta(
        kind=kind,
        id=external_id,
        title=clean_text(str(snippet.get("title") or "")) or "Untitled",
        channel=clean_text(str(snippet.get("channelTitle") or ""), 100),
        thumbnail_url=_thumb(snippet),
        duration_seconds=duration_seconds(details.get("duration")) if kind == "video" else None,
        item_count=int(count) if kind == "playlist" and isinstance(count, int) else None,
    )


class HttpxYouTubeAdapter:
    def __init__(self, transport: httpx.AsyncBaseTransport | None = None) -> None:
        self._transport = transport

    async def _get(self, path: str, params: dict[str, Any]) -> dict[str, Any]:
        try:
            async with httpx.AsyncClient(timeout=10, transport=self._transport) as client:
                r = await client.get(f"{_API}/{path}", params=params)
        except httpx.HTTPError as exc:
            raise ProviderUnavailableError("YouTube is unreachable right now.") from exc
        if r.status_code == 403 and ("quota" in r.text.lower() or "ratelimit" in r.text.lower()):
            raise ProviderUnavailableError("YouTube's daily quota is used up. Try again tomorrow.")
        if r.status_code == 404:
            raise ResourceGoneError(path)
        if r.status_code >= 400:
            raise ProviderUnavailableError(f"YouTube returned {r.status_code}.")
        data = r.json()
        return data if isinstance(data, dict) else {}

    async def search(self, api_key: str, query: str, kind: Kind | None) -> list[YouTubeMeta]:
        params = {"part": "snippet", "q": query, "maxResults": 10, "safeSearch": "moderate", "key": api_key}
        params["type"] = kind or "video,playlist"
        found = (await self._get("search", params)).get("items") or []
        order: list[str] = []
        videos: list[str] = []
        playlists: list[str] = []
        for item in found:
            ref = item.get("id") or {}
            if ref.get("kind") == "youtube#video" and _VIDEO_ID.match(str(ref.get("videoId", ""))):
                videos.append(ref["videoId"])
                order.append(ref["videoId"])
            elif ref.get("kind") == "youtube#playlist" and _PLAYLIST_ID.match(str(ref.get("playlistId", ""))):
                playlists.append(ref["playlistId"])
                order.append(ref["playlistId"])
        # Search snippets lack duration/item count; one batched details call per kind fills them in.
        details = {m.id: m for m in await self._details(api_key, "video", videos)}
        details |= {m.id: m for m in await self._details(api_key, "playlist", playlists)}
        return [details[i] for i in order if i in details]

    async def _details(self, api_key: str, kind: Kind, ids: list[str]) -> list[YouTubeMeta]:
        if not ids:
            return []
        params = {"part": "snippet,contentDetails", "id": ",".join(ids), "key": api_key}
        rows = (await self._get("videos" if kind == "video" else "playlists", params)).get("items") or []
        return [_meta(kind, str(r["id"]), r) for r in rows if isinstance(r, dict) and r.get("id")]

    async def lookup(self, api_key: str, kind: Kind, external_id: str) -> YouTubeMeta:
        found = await self._details(api_key, kind, [external_id])
        if not found:  # deleted, private, or never existed
            raise ResourceGoneError(external_id)
        return found[0]


def get_youtube_adapter() -> YouTubePort:
    return HttpxYouTubeAdapter()
