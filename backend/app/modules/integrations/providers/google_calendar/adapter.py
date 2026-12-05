from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
from typing import Any, Protocol
from urllib.parse import urlencode
from zoneinfo import ZoneInfo

import httpx

GOOGLE_CALENDAR_SCOPE = "https://www.googleapis.com/auth/calendar.events"
_AUTH_ENDPOINT = "https://accounts.google.com/o/oauth2/v2/auth"
_OAUTH_EXCHANGE_URL = "https://oauth2.googleapis.com/token"  # noqa: S105
_REVOKE_ENDPOINT = "https://oauth2.googleapis.com/revoke"
_EVENTS_ENDPOINT = "https://www.googleapis.com/calendar/v3/calendars/primary/events"


class IntegrationProviderError(Exception):
    """Base error for external integration failures."""


class ReauthRequiredError(IntegrationProviderError):
    """Raised when Google rejects/revokes credentials (401/invalid_grant)."""


class SyncCursorExpiredError(IntegrationProviderError):
    """Raised when Google returns 410 Gone for an obsolete syncToken."""


class ProviderUnavailableError(IntegrationProviderError):
    """Raised on upstream 429/5xx/timeouts so local planning stays isolated."""


@dataclass(frozen=True)
class OAuthTokenBundle:
    access_token: str
    refresh_token: str | None
    expires_at: datetime | None
    scopes: list[str]
    account_id: str | None = None


@dataclass(frozen=True)
class NormalizedGoogleEvent:
    external_id: str
    title: str
    start_at: datetime
    end_at: datetime
    timezone: str
    location: str | None
    is_cancelled: bool = False


@dataclass(frozen=True)
class GoogleSyncPage:
    events: list[NormalizedGoogleEvent]
    next_sync_token: str | None = None


class GoogleCalendarPort(Protocol):
    def build_authorize_url(self, *, client_id: str, redirect_uri: str, state: str, code_challenge: str) -> str: ...

    async def exchange_code(
        self, *, client_id: str, client_secret: str, redirect_uri: str, code: str, code_verifier: str
    ) -> OAuthTokenBundle: ...

    async def refresh_access_token(
        self, *, client_id: str, client_secret: str, refresh_token: str
    ) -> OAuthTokenBundle: ...

    async def revoke_token(self, token: str) -> None: ...

    async def fetch_events(
        self,
        access_token: str,
        *,
        sync_token: str | None,
        time_min: datetime,
        time_max: datetime,
        user_timezone: str,
    ) -> GoogleSyncPage: ...

    async def upsert_event(
        self,
        access_token: str,
        *,
        external_event_id: str | None,
        title: str,
        start_at: datetime,
        end_at: datetime,
        timezone: str,
        kairon_block_id: str,
    ) -> str: ...


def _parse_google_dt(block: dict[str, Any], user_timezone: str, *, is_end: bool = False) -> datetime | None:
    dt_raw = block.get("dateTime")
    if isinstance(dt_raw, str):
        parsed = datetime.fromisoformat(dt_raw.replace("Z", "+00:00"))
        return (
            parsed.astimezone(UTC) if parsed.tzinfo else parsed.replace(tzinfo=ZoneInfo(user_timezone)).astimezone(UTC)
        )
    date_raw = block.get("date")
    if isinstance(date_raw, str):
        d = datetime.fromisoformat(f"{date_raw}T00:00:00").replace(tzinfo=ZoneInfo(user_timezone))
        if is_end:
            return d.astimezone(UTC)
        return d.astimezone(UTC)
    return None


def normalize_google_event(raw: dict[str, Any], user_timezone: str) -> NormalizedGoogleEvent | None:
    ext_id = str(raw.get("id") or "").strip()
    if not ext_id:
        return None
    if raw.get("status") == "cancelled":
        now = datetime.now(UTC)
        return NormalizedGoogleEvent(
            external_id=ext_id[:256],
            title="Cancelled event",
            start_at=now,
            end_at=now + timedelta(minutes=30),
            timezone=user_timezone,
            location=None,
            is_cancelled=True,
        )

    start_at = _parse_google_dt(raw.get("start") or {}, user_timezone)
    end_at = _parse_google_dt(raw.get("end") or {}, user_timezone, is_end=True)
    if start_at is None or end_at is None or end_at <= start_at:
        return None

    # Enforce calendar_events <= 24h duration constraint cleanly on multi-day external events.
    if end_at - start_at > timedelta(hours=24):
        end_at = start_at + timedelta(hours=24)

    title = " ".join(str(raw.get("summary") or "Google Calendar event").split())[:200] or "Google Calendar event"
    loc_raw = raw.get("location")
    location = " ".join(str(loc_raw).split())[:200] if isinstance(loc_raw, str) and loc_raw.strip() else None
    tz = str((raw.get("start") or {}).get("timeZone") or user_timezone)[:64]
    return NormalizedGoogleEvent(
        external_id=ext_id[:256],
        title=title,
        start_at=start_at,
        end_at=end_at,
        timezone=tz,
        location=location,
    )


class HttpxGoogleCalendarAdapter:
    """Adapter around Google Calendar REST v3 + OAuth2 endpoints (doc 15 §6-7)."""

    def __init__(self, *, timeout: float = 15.0) -> None:
        self._timeout = timeout

    def build_authorize_url(self, *, client_id: str, redirect_uri: str, state: str, code_challenge: str) -> str:
        params = urlencode(
            {
                "client_id": client_id,
                "redirect_uri": redirect_uri,
                "response_type": "code",
                "scope": GOOGLE_CALENDAR_SCOPE,
                "access_type": "offline",
                "prompt": "consent",
                "include_granted_scopes": "true",
                "state": state,
                "code_challenge": code_challenge,
                "code_challenge_method": "S256",
            }
        )
        return f"{_AUTH_ENDPOINT}?{params}"

    async def exchange_code(
        self, *, client_id: str, client_secret: str, redirect_uri: str, code: str, code_verifier: str
    ) -> OAuthTokenBundle:
        async with httpx.AsyncClient(timeout=self._timeout) as client:
            resp = await client.post(
                _OAUTH_EXCHANGE_URL,
                data={
                    "client_id": client_id,
                    "client_secret": client_secret,
                    "redirect_uri": redirect_uri,
                    "grant_type": "authorization_code",
                    "code": code,
                    "code_verifier": code_verifier,
                },
            )
        return self._parse_token_response(resp)

    async def refresh_access_token(self, *, client_id: str, client_secret: str, refresh_token: str) -> OAuthTokenBundle:
        async with httpx.AsyncClient(timeout=self._timeout) as client:
            resp = await client.post(
                _OAUTH_EXCHANGE_URL,
                data={
                    "client_id": client_id,
                    "client_secret": client_secret,
                    "grant_type": "refresh_token",
                    "refresh_token": refresh_token,
                },
            )
        return self._parse_token_response(resp, existing_refresh=refresh_token)

    def _parse_token_response(self, resp: httpx.Response, *, existing_refresh: str | None = None) -> OAuthTokenBundle:
        if resp.status_code in {400, 401}:
            body = resp.json() if resp.headers.get("content-type", "").startswith("application/json") else {}
            if body.get("error") == "invalid_grant":
                raise ReauthRequiredError("Google Calendar access expired or was revoked.")
            raise ReauthRequiredError("Could not authorize Google Calendar.")
        if resp.status_code >= 500 or resp.status_code == 429:
            raise ProviderUnavailableError("Google Calendar is temporarily unavailable.")
        data = resp.json()
        expires_in = int(data.get("expires_in", 3600))
        scopes = str(data.get("scope") or GOOGLE_CALENDAR_SCOPE).split()
        return OAuthTokenBundle(
            access_token=str(data["access_token"]),
            refresh_token=data.get("refresh_token") or existing_refresh,
            expires_at=datetime.now(UTC) + timedelta(seconds=expires_in),
            scopes=scopes,
        )

    async def revoke_token(self, token: str) -> None:
        try:
            async with httpx.AsyncClient(timeout=self._timeout) as client:
                await client.post(_REVOKE_ENDPOINT, params={"token": token})
        except httpx.HTTPError:
            pass  # Disconnect stays authoritative even if provider revocation endpoint is unreachable.

    async def fetch_events(
        self,
        access_token: str,
        *,
        sync_token: str | None,
        time_min: datetime,
        time_max: datetime,
        user_timezone: str,
    ) -> GoogleSyncPage:
        items: list[NormalizedGoogleEvent] = []
        page_token: str | None = None
        next_sync_token: str | None = None
        headers = {"Authorization": f"Bearer {access_token}"}

        try:
            async with httpx.AsyncClient(timeout=self._timeout) as client:
                while True:
                    params: dict[str, Any] = {"maxResults": 250, "singleEvents": "true", "showDeleted": "true"}
                    if sync_token:
                        params["syncToken"] = sync_token
                    else:
                        params["timeMin"] = time_min.astimezone(UTC).isoformat()
                        params["timeMax"] = time_max.astimezone(UTC).isoformat()
                    if page_token:
                        params["pageToken"] = page_token
                    resp = await client.get(_EVENTS_ENDPOINT, headers=headers, params=params)
                    if resp.status_code == 401:
                        raise ReauthRequiredError("Google Calendar token expired.")
                    if resp.status_code == 410:
                        raise SyncCursorExpiredError("Google Calendar sync cursor expired.")
                    if resp.status_code in {429, 500, 502, 503, 504} or resp.status_code >= 400:
                        raise ProviderUnavailableError("Could not reach Google Calendar.")
                    payload = resp.json()
                    for raw in payload.get("items", []):
                        norm = normalize_google_event(raw, user_timezone)
                        if norm is not None:
                            items.append(norm)
                    page_token = payload.get("nextPageToken")
                    next_sync_token = payload.get("nextSyncToken") or next_sync_token
                    if not page_token:
                        break
        except httpx.HTTPError as exc:
            raise ProviderUnavailableError("Could not reach Google Calendar.") from exc
        return GoogleSyncPage(events=items, next_sync_token=next_sync_token)

    async def upsert_event(
        self,
        access_token: str,
        *,
        external_event_id: str | None,
        title: str,
        start_at: datetime,
        end_at: datetime,
        timezone: str,
        kairon_block_id: str,
    ) -> str:
        headers = {"Authorization": f"Bearer {access_token}"}
        body = {
            "summary": title,
            "start": {"dateTime": start_at.astimezone(UTC).isoformat(), "timeZone": timezone},
            "end": {"dateTime": end_at.astimezone(UTC).isoformat(), "timeZone": timezone},
            "extendedProperties": {"private": {"kairon_block_id": kairon_block_id}},
        }
        try:
            async with httpx.AsyncClient(timeout=self._timeout) as client:
                if external_event_id:
                    resp = await client.put(f"{_EVENTS_ENDPOINT}/{external_event_id}", headers=headers, json=body)
                    if resp.status_code == 404:
                        resp = await client.post(_EVENTS_ENDPOINT, headers=headers, json=body)
                else:
                    resp = await client.post(_EVENTS_ENDPOINT, headers=headers, json=body)
                if resp.status_code == 401:
                    raise ReauthRequiredError("Google Calendar token expired.")
                if resp.status_code >= 400:
                    raise ProviderUnavailableError("Could not write event to Google Calendar.")
                return str(resp.json()["id"])
        except httpx.HTTPError as exc:
            raise ProviderUnavailableError("Could not write event to Google Calendar.") from exc


def get_google_calendar_adapter() -> GoogleCalendarPort:
    return HttpxGoogleCalendarAdapter()
