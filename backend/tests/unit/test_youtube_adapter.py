"""Phase 19: YouTube URL parsing is the SSRF guard (ids only, YouTube hosts only); durations and quota map cleanly."""

import httpx
import pytest

from app.modules.integrations.providers.errors import ProviderUnavailableError, ResourceGoneError
from app.modules.integrations.providers.youtube.adapter import (
    HttpxYouTubeAdapter,
    duration_seconds,
    parse_youtube_url,
)

VID = "dQw4w9WgXcQ"
PL = "PLx0sYbCqOb8TBPRdmBHs5Iftvv9TPboYG"


@pytest.mark.parametrize(
    ("url", "expected"),
    [
        (f"https://www.youtube.com/watch?v={VID}&t=42", ("video", VID)),
        (f"https://youtu.be/{VID}?si=abc", ("video", VID)),
        (f"https://m.youtube.com/shorts/{VID}", ("video", VID)),
        (f"https://www.youtube.com/embed/{VID}", ("video", VID)),
        (f"https://www.youtube.com/playlist?list={PL}", ("playlist", PL)),
        (f"https://www.youtube.com/watch?v={VID}&list={PL}", ("video", VID)),
    ],
)
def test_accepts_youtube_links(url: str, expected: tuple[str, str]) -> None:
    assert parse_youtube_url(url) == expected


@pytest.mark.parametrize(
    "url",
    [
        f"https://youtube.com.evil.example/watch?v={VID}",
        f"https://evil.example/?u=https://youtu.be/{VID}",
        f"https://user@www.youtube.com/watch?v={VID}",
        f"https://www.youtube.com:8080/watch?v={VID}",
        f"javascript://www.youtube.com/watch?v={VID}",
        "http://169.254.169.254/latest/meta-data",
        "https://www.youtube.com/watch?v=../../etc",
        "https://www.youtube.com/@channel",
        "not a url",
    ],
)
def test_rejects_everything_else(url: str) -> None:
    assert parse_youtube_url(url) is None


@pytest.mark.parametrize(
    ("iso", "seconds"),
    [("PT4M13S", 253), ("PT1H", 3600), ("P1DT2M", 86520), ("PT0S", 0), ("P0D", 0), ("", None), ("junk", None)],
)
def test_duration(iso: str, seconds: int | None) -> None:
    assert duration_seconds(iso) == seconds


def _adapter(status: int, body: object) -> HttpxYouTubeAdapter:
    return HttpxYouTubeAdapter(httpx.MockTransport(lambda _: httpx.Response(status, json=body)))


async def test_quota_is_provider_unavailable() -> None:
    body = {"error": {"errors": [{"reason": "quotaExceeded"}]}}
    with pytest.raises(ProviderUnavailableError, match="quota"):
        await _adapter(403, body).lookup("k", "video", VID)


async def test_private_or_deleted_is_gone() -> None:
    with pytest.raises(ResourceGoneError):
        await _adapter(200, {"items": []}).lookup("k", "video", VID)


async def test_lookup_normalizes_and_drops_foreign_thumbnails() -> None:
    item = {
        "id": VID,
        "snippet": {
            "title": "Graphs\n in 4 min",
            "channelTitle": "CS",
            "thumbnails": {"medium": {"url": "https://evil.example/x.png"}},
        },
        "contentDetails": {"duration": "PT4M13S"},
    }
    meta = await _adapter(200, {"items": [item]}).lookup("k", "video", VID)
    assert (meta.duration_seconds, meta.thumbnail_url, meta.url) == (
        253,
        None,
        f"https://www.youtube.com/watch?v={VID}",
    )
