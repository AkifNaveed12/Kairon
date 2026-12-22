"""Read-only import of a Google Calendar "secret address in iCal format" (no OAuth, no Google app approval).

Only Google's own iCal host is fetched (SSRF guard); recurring events are expanded into single instances inside the
sync window, the same shape the OAuth sync stores.
"""

from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
from urllib.parse import urlsplit
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

import httpx
from dateutil.rrule import rrulestr

from app.core.errors import AppError

MAX_BYTES = 5 * 1024 * 1024
_HOST = "calendar.google.com"


@dataclass(frozen=True)
class IcsEvent:
    external_id: str
    title: str
    location: str | None
    start_at: datetime
    end_at: datetime
    timezone: str


def check_url(url: str) -> str:
    url = url.strip()
    if url.startswith("webcal://"):
        url = "https://" + url.removeprefix("webcal://")
    parts = urlsplit(url)
    if (
        parts.scheme != "https"
        or parts.hostname != _HOST
        or parts.port not in (None, 443)
        or parts.username
        or not parts.path.startswith("/calendar/ical/")
        or not parts.path.endswith(".ics")
    ):
        raise AppError(
            422,
            "VALIDATION_ERROR",
            "Paste the “Secret address in iCal format” from Google Calendar settings.",
            {"url": "Must be a https://calendar.google.com/calendar/ical/…/basic.ics link."},
        )
    return url


async def fetch(url: str) -> str:
    try:
        async with httpx.AsyncClient(timeout=15, follow_redirects=False) as client:
            async with client.stream("GET", check_url(url)) as r:
                if r.status_code == 404:
                    raise AppError(422, "INVALID_TOKEN", "Google doesn't recognise that link. Copy it again.")
                if r.status_code >= 400 or r.is_redirect:
                    raise AppError(503, "PROVIDER_UNAVAILABLE", f"Google Calendar returned {r.status_code}.")
                body = b""
                async for chunk in r.aiter_bytes():
                    body += chunk
                    if len(body) > MAX_BYTES:
                        raise AppError(422, "VALIDATION_ERROR", "That calendar is too large to import.")
    except httpx.HTTPError as exc:
        raise AppError(503, "PROVIDER_UNAVAILABLE", "Google Calendar is unreachable right now.") from exc
    text = body.decode("utf-8", errors="replace")
    if "BEGIN:VCALENDAR" not in text:
        raise AppError(422, "INVALID_TOKEN", "That link didn't return a calendar.")
    return text


def _lines(text: str) -> list[str]:
    out: list[str] = []
    for raw in text.replace("\r\n", "\n").split("\n"):
        if raw[:1] in (" ", "\t") and out:
            out[-1] += raw[1:]  # RFC 5545 line folding
        elif raw:
            out.append(raw)
    return out


def _unescape(v: str) -> str:
    return v.replace("\\n", " ").replace("\\N", " ").replace("\\,", ",").replace("\\;", ";").replace("\\\\", "\\")


def _when(params: dict[str, str], value: str, tz: ZoneInfo) -> datetime | None:
    """None for all-day dates: they don't block hours, so they're not imported as fixed time."""
    if params.get("VALUE") == "DATE" or len(value) == 8:
        return None
    if value.endswith("Z"):
        return datetime.strptime(value, "%Y%m%dT%H%M%SZ").replace(tzinfo=UTC)
    zone = tz
    if "TZID" in params:
        try:
            zone = ZoneInfo(params["TZID"])
        except (ZoneInfoNotFoundError, ValueError):
            zone = tz
    return datetime.strptime(value, "%Y%m%dT%H%M%S").replace(tzinfo=zone)


def _duration(v: str) -> timedelta:
    sign = -1 if v.startswith("-") else 1
    num, total, in_time = "", timedelta(), False
    for ch in v.lstrip("+-"):
        if ch in "PT":
            in_time = in_time or ch == "T"
        elif ch.isdigit():
            num += ch
        else:
            n = int(num or 0)
            num = ""
            unit = {"W": timedelta(weeks=n), "D": timedelta(days=n), "H": timedelta(hours=n), "S": timedelta(seconds=n)}
            total += timedelta(minutes=n) if ch == "M" and in_time else unit.get(ch, timedelta())
    return sign * total


Prop = tuple[dict[str, str], str]


def parse(text: str, tz: ZoneInfo, start: datetime, end: datetime) -> list[IcsEvent]:
    """Timed events overlapping [start, end), recurring ones expanded; cancelled and all-day events skipped."""
    blocks: list[dict[str, list[Prop]]] = []
    cur: dict[str, list[Prop]] | None = None
    for line in _lines(text):
        if line == "BEGIN:VEVENT":
            cur = {}
        elif line == "END:VEVENT" and cur is not None:
            blocks.append(cur)
            cur = None
        elif cur is not None and ":" in line:
            head, value = line.split(":", 1)
            name, *rest = head.split(";")
            params = dict(p.split("=", 1) for p in rest if "=" in p)
            values = value.split(",") if name.upper() == "EXDATE" else [value]
            cur.setdefault(name.upper(), []).extend((params, v) for v in values)

    def one(ev: dict[str, list[Prop]], key: str) -> Prop | None:
        return ev[key][0] if ev.get(key) else None

    overrides = {
        (uid[1], at)
        for ev in blocks
        if (rid := one(ev, "RECURRENCE-ID")) and (uid := one(ev, "UID")) and (at := _when(rid[0], rid[1], tz))
    }
    out: list[IcsEvent] = []
    for ev in blocks:
        status, uid, dts = one(ev, "STATUS"), one(ev, "UID"), one(ev, "DTSTART")
        if dts is None or uid is None or (status and status[1].upper() == "CANCELLED"):
            continue
        first = _when(dts[0], dts[1], tz)
        if first is None:
            continue
        dte, dur = one(ev, "DTEND"), one(ev, "DURATION")
        last = _when(dte[0], dte[1], tz) if dte else None
        length = (last - first) if last else (_duration(dur[1]) if dur else timedelta())
        if length <= timedelta():
            continue
        summary, loc = one(ev, "SUMMARY"), one(ev, "LOCATION")
        title = (_unescape(summary[1]).strip() if summary else "") or "Busy"
        rrule = one(ev, "RRULE")
        if rrule and not one(ev, "RECURRENCE-ID"):
            excluded = {_when(p, v, tz) for p, v in ev.get("EXDATE", [])}
            rule = rrulestr(rrule[1], dtstart=first)
            starts = [
                s
                for s in rule.between(start - length, end, inc=True)
                if s not in excluded and (uid[1], s) not in overrides
            ]
        else:
            starts = [first] if first < end and first + length > start else []
        zone = getattr(first.tzinfo, "key", None) or tz.key
        out.extend(
            IcsEvent(
                external_id=f"ics:{uid[1][:150]}:{s.astimezone(UTC):%Y%m%dT%H%M%SZ}",
                title=title[:200],
                location=_unescape(loc[1]).strip()[:200] or None if loc else None,
                start_at=s.astimezone(UTC),
                end_at=(s + length).astimezone(UTC),
                timezone=zone,
            )
            for s in starts
        )
    return out


def window(now: datetime) -> tuple[datetime, datetime]:
    return now - timedelta(days=7), now + timedelta(days=60)
