from uuid import uuid4

import pytest

from app.core.errors import AppError
from app.modules.integrations.providers.google_calendar.adapter import (
    GOOGLE_CALENDAR_SCOPE,
    HttpxGoogleCalendarAdapter,
    normalize_google_event,
)
from app.modules.integrations.security import (
    create_oauth_state,
    decrypt_token,
    encrypt_token,
    generate_pkce_pair,
    verify_oauth_state,
)


def test_token_encryption_and_single_use_pkce_state() -> None:
    secret = "ya29.test-access-token-value"
    ct = encrypt_token(secret)
    assert secret not in ct
    assert decrypt_token(ct) == secret

    with pytest.raises(AppError) as bad_ct:
        decrypt_token("not-a-valid-fernet-token")
    assert bad_ct.value.code == "REAUTHORIZATION_REQUIRED"

    uid = uuid4()
    verifier, challenge = generate_pkce_pair()
    assert len(verifier) >= 43 and challenge != verifier

    state = create_oauth_state(uid, "google_calendar", verifier)
    parsed_uid, parsed_verifier = verify_oauth_state(state, "google_calendar")
    assert parsed_uid == uid
    assert parsed_verifier == verifier

    # Replay of single-use state fails cleanly.
    with pytest.raises(AppError) as replay:
        verify_oauth_state(state, "google_calendar")
    assert replay.value.code == "INVALID_OAUTH_STATE"

    # Cross-provider state fails cleanly.
    other_state = create_oauth_state(uid, "github", verifier)
    with pytest.raises(AppError):
        verify_oauth_state(other_state, "google_calendar")


def test_google_event_normalization_and_minimum_scope_url() -> None:
    adapter = HttpxGoogleCalendarAdapter()
    url = adapter.build_authorize_url(
        client_id="cid-1",
        redirect_uri="https://api.example/callback",
        state="st-1",
        code_challenge="chal-1",
    )
    assert "code_challenge_method=S256" in url
    assert GOOGLE_CALENDAR_SCOPE.split("/")[-1] in url
    assert "gmail" not in url.lower() and "drive" not in url.lower()

    # Multi-day event clamps cleanly to <= 24 hours to match calendar_events check constraint.
    multi = normalize_google_event(
        {
            "id": "evt-multi",
            "summary": "University Retreat",
            "start": {"date": "2026-12-10"},
            "end": {"date": "2026-12-13"},
        },
        "Asia/Karachi",
    )
    assert multi is not None
    assert (multi.end_at - multi.start_at).total_seconds() == 24 * 3600

    cancelled = normalize_google_event({"id": "evt-del", "status": "cancelled"}, "UTC")
    assert cancelled is not None and cancelled.is_cancelled is True


async def test_google_adapter_http_status_mapping(monkeypatch: pytest.MonkeyPatch) -> None:
    import httpx

    from app.modules.integrations.providers.google_calendar.adapter import (
        ProviderUnavailableError,
        ReauthRequiredError,
        SyncCursorExpiredError,
    )

    statuses = iter([401, 410, 503, 400])

    def _handler(request: httpx.Request) -> httpx.Response:
        code = next(statuses)
        if code == 400:
            return httpx.Response(400, json={"error": "invalid_grant"})
        return httpx.Response(code, json={"error": "simulated"})

    transport = httpx.MockTransport(_handler)
    real_async_client = httpx.AsyncClient
    monkeypatch.setattr(httpx, "AsyncClient", lambda **kw: real_async_client(transport=transport, **kw))

    adapter = HttpxGoogleCalendarAdapter()
    now = __import__("datetime").datetime.now(__import__("datetime").timezone.utc)
    with pytest.raises(ReauthRequiredError):
        await adapter.fetch_events("tok", sync_token=None, time_min=now, time_max=now, user_timezone="UTC")
    with pytest.raises(SyncCursorExpiredError):
        await adapter.fetch_events("tok", sync_token="old", time_min=now, time_max=now, user_timezone="UTC")
    with pytest.raises(ProviderUnavailableError):
        await adapter.fetch_events("tok", sync_token=None, time_min=now, time_max=now, user_timezone="UTC")
    with pytest.raises(ReauthRequiredError):
        await adapter.refresh_access_token(client_id="c", client_secret="s", refresh_token="r")
