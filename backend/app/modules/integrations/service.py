from datetime import UTC, datetime, timedelta
from uuid import UUID
from zoneinfo import ZoneInfo

from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.errors import AppError
from app.modules.calendar.models import CalendarEvent
from app.modules.integrations import ical
from app.modules.integrations.models import CalendarExportMapping, Integration, IntegrationToken
from app.modules.integrations.providers.errors import (
    ProviderUnavailableError,
    ReauthRequiredError,
    SyncCursorExpiredError,
)
from app.modules.integrations.providers.google_calendar.adapter import (
    GOOGLE_CALENDAR_SCOPE,
    GoogleCalendarPort,
    OAuthTokenBundle,
)
from app.modules.integrations.schemas import (
    DisconnectOut,
    GoogleSyncIn,
    GoogleSyncOut,
    IntegrationOut,
    IntegrationsListOut,
    OAuthConnectOut,
)
from app.modules.integrations.security import (
    consume_oauth_state,
    create_oauth_state,
    decrypt_token,
    encrypt_token,
    generate_pkce_pair,
)
from app.modules.notifications import service as notifications_service
from app.modules.profile import service as profile_service
from app.modules.rescheduling import service as rescheduling_service
from app.modules.scheduling.models import ScheduleBlock

PROVIDERS = ("google_calendar", "github", "notion", "youtube")
_GOOGLE = "google_calendar"


def _require_google_oauth() -> tuple[str, str, str]:
    s = get_settings()
    if not (s.google_oauth_client_id and s.google_oauth_client_secret and s.google_oauth_redirect_uri):
        raise AppError(
            503,
            "INTEGRATION_NOT_CONFIGURED",
            "Google Calendar integration is not configured on this server.",
        )
    return s.google_oauth_client_id, s.google_oauth_client_secret, s.google_oauth_redirect_uri


async def _get_or_create_integration(db: AsyncSession, user_id: UUID, provider: str) -> Integration:
    row = (
        await db.execute(select(Integration).where(Integration.user_id == user_id, Integration.provider == provider))
    ).scalar_one_or_none()
    if row is None:
        row = Integration(user_id=user_id, provider=provider, status="disconnected")
        db.add(row)
        await db.flush()
    return row


async def list_integrations(db: AsyncSession, user_id: UUID) -> IntegrationsListOut:
    rows = {
        r.provider: r for r in (await db.execute(select(Integration).where(Integration.user_id == user_id))).scalars()
    }
    items = []
    for p in PROVIDERS:
        r = rows.get(p)
        status = r.status if r else "disconnected"
        if p == "youtube":  # no per-user account: available whenever the server has an API key
            status = "connected" if get_settings().youtube_api_key else "disconnected"
        items.append(
            IntegrationOut(
                provider=p,
                status=status,
                external_account_id=r.external_account_id if r else None,
                scopes=list(r.scopes) if r else [],
                last_synced_at=r.last_sync_at if r else None,
                last_error=r.last_error if r else None,
            )
        )
    return IntegrationsListOut(items=items)


async def start_google_connect(db: AsyncSession, user_id: UUID, *, adapter: GoogleCalendarPort) -> OAuthConnectOut:
    client_id, _, redirect_uri = _require_google_oauth()
    integration = await _get_or_create_integration(db, user_id, _GOOGLE)
    if integration.status in {"disconnected", "reauthorization_required", "error"}:
        integration.status = "pending"
        integration.last_error = None
        await db.flush()

    verifier, challenge = generate_pkce_pair()
    state = create_oauth_state(user_id, _GOOGLE, verifier)
    auth_url = adapter.build_authorize_url(
        client_id=client_id,
        redirect_uri=redirect_uri,
        state=state,
        code_challenge=challenge,
    )
    return OAuthConnectOut(authorization_url=auth_url, state=state)


PASTED = "token"  # scopes marker: the user pasted this key, so never "revoke" it through our OAuth app


async def connect_with_token(
    db: AsyncSession, user_id: UUID, provider: str, token: str, account: str | None
) -> IntegrationOut:
    """Store a key the provider already accepted (checked by the caller) exactly where OAuth tokens live."""
    integration = await _get_or_create_integration(db, user_id, provider)
    await _store_tokens(db, integration, OAuthTokenBundle(token, None, None, []))
    integration.status, integration.scopes, integration.last_error = "connected", [PASTED], None
    integration.external_account_id = account
    await db.flush()
    return IntegrationOut(provider=provider, status="connected", external_account_id=account)


async def user_token(db: AsyncSession, user_id: UUID, provider: str) -> str | None:
    """The user's own connected key for a provider, if they pasted one."""
    row = (
        await db.execute(
            select(IntegrationToken.encrypted_access_token)
            .join(Integration, Integration.id == IntegrationToken.integration_id)
            .where(Integration.user_id == user_id, Integration.provider == provider, Integration.status == "connected")
        )
    ).scalar_one_or_none()
    return decrypt_token(row) if row else None


async def _store_tokens(db: AsyncSession, integration: Integration, bundle: OAuthTokenBundle) -> None:
    enc_access = encrypt_token(bundle.access_token)
    enc_refresh = encrypt_token(bundle.refresh_token) if bundle.refresh_token else None
    tok = (
        await db.execute(select(IntegrationToken).where(IntegrationToken.integration_id == integration.id))
    ).scalar_one_or_none()
    if tok is None:
        tok = IntegrationToken(
            integration_id=integration.id,
            user_id=integration.user_id,
            encrypted_access_token=enc_access,
            encrypted_refresh_token=enc_refresh,
            expires_at=bundle.expires_at,
        )
        db.add(tok)
    else:
        tok.encrypted_access_token = enc_access
        if enc_refresh is not None:
            tok.encrypted_refresh_token = enc_refresh
        tok.expires_at = bundle.expires_at
    await db.flush()


async def complete_google_callback(
    db: AsyncSession,
    *,
    code: str,
    state: str,
    adapter: GoogleCalendarPort,
) -> IntegrationOut:
    user_id, code_verifier = await consume_oauth_state(db, state, _GOOGLE)
    client_id, client_secret, redirect_uri = _require_google_oauth()
    integration = await _get_or_create_integration(db, user_id, _GOOGLE)

    try:
        bundle = await adapter.exchange_code(
            client_id=client_id,
            client_secret=client_secret,
            redirect_uri=redirect_uri,
            code=code,
            code_verifier=code_verifier,
        )
    except (ReauthRequiredError, ProviderUnavailableError) as exc:
        integration.status = "disconnected" if integration.status == "pending" else "error"
        integration.last_error = str(exc)[:500]
        await db.flush()
        raise AppError(502, "GOOGLE_OAUTH_FAILED", str(exc)) from exc

    await _store_tokens(db, integration, bundle)
    integration.status = "connected"
    integration.scopes = bundle.scopes or [GOOGLE_CALENDAR_SCOPE]
    if bundle.account_id:
        integration.external_account_id = bundle.account_id[:160]
    integration.last_error = None
    await db.flush()
    return IntegrationOut(
        provider=integration.provider,
        status=integration.status,
        external_account_id=integration.external_account_id,
        scopes=list(integration.scopes),
        last_synced_at=integration.last_sync_at,
        last_error=integration.last_error,
    )


async def _refresh_token_record(
    db: AsyncSession, integration: Integration, tok: IntegrationToken, *, adapter: GoogleCalendarPort
) -> str:
    if not tok.encrypted_refresh_token:
        raise ReauthRequiredError("Google Calendar session expired. Reconnect.")
    client_id, client_secret, _ = _require_google_oauth()
    bundle = await adapter.refresh_access_token(
        client_id=client_id,
        client_secret=client_secret,
        refresh_token=decrypt_token(tok.encrypted_refresh_token),
    )
    await _store_tokens(db, integration, bundle)
    return bundle.access_token


async def sync_google_calendar(
    db: AsyncSession,
    user_id: UUID,
    body: GoogleSyncIn,
    *,
    adapter: GoogleCalendarPort,
) -> GoogleSyncOut:
    """Pulls external events via cursor into `calendar_events` and optionally exports selected schedule blocks.

    On upstream outage or revoked credentials, persists the state on `integrations` and surfaces
    cleanly without corrupting or deleting existing local commitments or schedules (planning.md §30).
    """
    integration = (
        await db.execute(select(Integration).where(Integration.user_id == user_id, Integration.provider == _GOOGLE))
    ).scalar_one_or_none()
    if integration is None or integration.status in {"disconnected", "pending"}:
        raise AppError(409, "INTEGRATION_NOT_CONNECTED", "Connect Google Calendar before syncing.")
    if integration.status == "reauthorization_required":
        raise AppError(409, "REAUTHORIZATION_REQUIRED", "Google Calendar needs reconnection.")

    tok = (
        await db.execute(select(IntegrationToken).where(IntegrationToken.integration_id == integration.id))
    ).scalar_one_or_none()
    if tok is None:
        integration.status = "reauthorization_required"
        integration.last_error = "Missing stored credentials."
        await db.flush()
        return GoogleSyncOut(status="reauthorization_required")
    if ICAL in (integration.scopes or []):
        return await _sync_ical(db, user_id, integration, decrypt_token(tok.encrypted_access_token))

    now = datetime.now(UTC)
    time_min = body.start or (now - timedelta(days=7))
    time_max = body.end or (now + timedelta(days=30))
    if time_max <= time_min:
        raise AppError(422, "INVALID_RANGE", "End time must be after start time.")
    user_tz = (await profile_service.get_profile(db, user_id)).timezone

    access_token = decrypt_token(tok.encrypted_access_token)
    try:
        if tok.expires_at is not None and tok.expires_at <= now + timedelta(seconds=60):
            access_token = await _refresh_token_record(db, integration, tok, adapter=adapter)

        try:
            page = await adapter.fetch_events(
                access_token,
                sync_token=integration.sync_cursor,
                time_min=time_min,
                time_max=time_max,
                user_timezone=user_tz,
            )
        except ReauthRequiredError:
            access_token = await _refresh_token_record(db, integration, tok, adapter=adapter)
            page = await adapter.fetch_events(
                access_token,
                sync_token=integration.sync_cursor,
                time_min=time_min,
                time_max=time_max,
                user_timezone=user_tz,
            )
        except SyncCursorExpiredError:
            integration.sync_cursor = None
            page = await adapter.fetch_events(
                access_token,
                sync_token=None,
                time_min=time_min,
                time_max=time_max,
                user_timezone=user_tz,
            )
    except ReauthRequiredError as exc:
        integration.status = "reauthorization_required"
        integration.last_error = str(exc)[:500]
        await db.flush()
        await notifications_service.notify_reauth(db, user_id, _GOOGLE, "Google Calendar")
        return GoogleSyncOut(status="reauthorization_required")
    except ProviderUnavailableError as exc:
        integration.status = "error"
        integration.last_error = str(exc)[:500]
        await db.flush()
        return GoogleSyncOut(status="error")

    existing_rows = {
        r.external_id: r
        for r in (
            await db.execute(
                select(CalendarEvent).where(
                    CalendarEvent.user_id == user_id,
                    CalendarEvent.source == "google",
                    CalendarEvent.external_id.is_not(None),
                )
            )
        ).scalars()
    }

    created = updated = deleted = 0
    for ev in page.events:
        existing = existing_rows.get(ev.external_id)
        if ev.is_cancelled:
            if existing is not None:
                await db.delete(existing)
                deleted += 1
            continue
        if existing is not None:
            changed = (
                existing.title != ev.title
                or existing.start_at != ev.start_at
                or existing.end_at != ev.end_at
                or existing.location != ev.location
                or existing.timezone != ev.timezone
            )
            if changed:
                existing.title = ev.title
                existing.start_at = ev.start_at
                existing.end_at = ev.end_at
                existing.location = ev.location
                existing.timezone = ev.timezone
                existing.version += 1
                updated += 1
        else:
            row = CalendarEvent(
                user_id=user_id,
                title=ev.title,
                location=ev.location,
                start_at=ev.start_at,
                end_at=ev.end_at,
                timezone=ev.timezone,
                is_fixed=True,
                source="google",
                external_id=ev.external_id,
            )
            db.add(row)
            existing_rows[ev.external_id] = row
            created += 1

    exported = 0
    if body.export_block_ids:
        blocks = list(
            (
                await db.execute(
                    select(ScheduleBlock).where(
                        ScheduleBlock.user_id == user_id,
                        ScheduleBlock.id.in_(body.export_block_ids),
                    )
                )
            ).scalars()
        )
        mappings = {
            m.schedule_block_id: m
            for m in (
                await db.execute(
                    select(CalendarExportMapping).where(
                        CalendarExportMapping.user_id == user_id,
                        CalendarExportMapping.provider == _GOOGLE,
                        CalendarExportMapping.schedule_block_id.in_([b.id for b in blocks]),
                    )
                )
            ).scalars()
        }
        try:
            for block in blocks:
                mapping = mappings.get(block.id)
                ext_id = await adapter.upsert_event(
                    access_token,
                    external_event_id=mapping.external_event_id if mapping else None,
                    title=block.title,
                    start_at=block.start_at,
                    end_at=block.end_at,
                    timezone=user_tz,
                    kairon_block_id=str(block.id),
                )
                if mapping is None:
                    db.add(
                        CalendarExportMapping(
                            user_id=user_id,
                            provider=_GOOGLE,
                            schedule_block_id=block.id,
                            external_event_id=ext_id,
                            last_exported_at=now,
                        )
                    )
                else:
                    mapping.external_event_id = ext_id
                    mapping.last_exported_at = now
                exported += 1
        except (ReauthRequiredError, ProviderUnavailableError) as exc:
            integration.status = "error" if isinstance(exc, ProviderUnavailableError) else "reauthorization_required"
            integration.last_error = str(exc)[:500]
            await db.flush()
            if integration.status == "reauthorization_required":
                await notifications_service.notify_reauth(db, user_id, _GOOGLE, "Google Calendar")
            return GoogleSyncOut(status=integration.status, created=created, updated=updated, deleted=deleted)

    integration.status = "connected"
    integration.sync_cursor = page.next_sync_token or integration.sync_cursor
    integration.last_sync_at = now
    integration.last_error = None
    await db.flush()

    if created + updated + deleted > 0:
        await rescheduling_service.trigger_for_mutation(
            db,
            user_id,
            reason="calendar_changed",
            trigger_label="synced Google Calendar events",
            notify_user=True,
        )

    return GoogleSyncOut(
        status="completed",
        created=created,
        updated=updated,
        deleted=deleted,
        exported=exported,
    )


ICAL = "ical"  # scopes marker: connected through the secret iCal link (read-only, no Google grant)


async def connect_google_ical(db: AsyncSession, user_id: UUID, url: str) -> GoogleSyncOut:
    """Connect Google Calendar read-only via its secret iCal address, then import right away."""
    url = ical.check_url(url)
    await ical.fetch(url)  # fail before storing anything if Google rejects the link
    integration = await _get_or_create_integration(db, user_id, _GOOGLE)
    await _store_tokens(db, integration, OAuthTokenBundle(url, None, None, []))
    integration.status, integration.scopes, integration.sync_cursor = "connected", [ICAL], None
    integration.external_account_id = "iCal link"
    await db.flush()
    return await _sync_ical(db, user_id, integration, url)


async def _sync_ical(db: AsyncSession, user_id: UUID, integration: Integration, url: str) -> GoogleSyncOut:
    now = datetime.now(UTC)
    lo, hi = ical.window(now)
    try:
        text = await ical.fetch(url)
    except AppError as exc:
        integration.status = "reauthorization_required" if exc.code == "INVALID_TOKEN" else "error"
        integration.last_error = exc.message[:500]
        await db.flush()
        return GoogleSyncOut(status=integration.status)
    tz = ZoneInfo((await profile_service.get_profile(db, user_id)).timezone)
    events = {e.external_id: e for e in ical.parse(text, tz, lo, hi)}
    rows = {
        r.external_id: r
        for r in (
            await db.execute(
                select(CalendarEvent).where(
                    CalendarEvent.user_id == user_id,
                    CalendarEvent.source == "google",
                    CalendarEvent.external_id.like("ics:%"),
                    CalendarEvent.end_at > lo,
                )
            )
        ).scalars()
        if r.external_id
    }
    created = updated = deleted = 0
    for ext_id, stale in rows.items():
        if ext_id not in events:
            await db.delete(stale)
            deleted += 1
    for ext_id, ev in events.items():
        row = rows.get(ext_id)
        if row is None:
            db.add(
                CalendarEvent(
                    user_id=user_id,
                    title=ev.title,
                    location=ev.location,
                    start_at=ev.start_at,
                    end_at=ev.end_at,
                    timezone=ev.timezone,
                    is_fixed=True,
                    source="google",
                    external_id=ext_id,
                )
            )
            created += 1
        elif (row.title, row.location, row.end_at, row.timezone) != (ev.title, ev.location, ev.end_at, ev.timezone):
            row.title, row.location, row.end_at, row.timezone = ev.title, ev.location, ev.end_at, ev.timezone
            row.version += 1
            updated += 1
    integration.status, integration.last_sync_at, integration.last_error = "connected", now, None
    await db.flush()
    if created + updated + deleted:
        await rescheduling_service.trigger_for_mutation(
            db, user_id, reason="calendar_changed", trigger_label="synced Google Calendar events", notify_user=True
        )
    return GoogleSyncOut(status="completed", created=created, updated=updated, deleted=deleted)


async def disconnect_google_calendar(db: AsyncSession, user_id: UUID, *, adapter: GoogleCalendarPort) -> DisconnectOut:
    integration = (
        await db.execute(select(Integration).where(Integration.user_id == user_id, Integration.provider == _GOOGLE))
    ).scalar_one_or_none()
    if integration is not None:
        tok = (
            await db.execute(select(IntegrationToken).where(IntegrationToken.integration_id == integration.id))
        ).scalar_one_or_none()
        if tok is not None:
            raw_revoke = tok.encrypted_refresh_token or tok.encrypted_access_token
            try:
                if ICAL not in (integration.scopes or []):
                    await adapter.revoke_token(decrypt_token(raw_revoke))
            except AppError:
                pass
            await db.execute(delete(IntegrationToken).where(IntegrationToken.id == tok.id))
        await db.execute(
            delete(CalendarExportMapping).where(
                CalendarExportMapping.user_id == user_id, CalendarExportMapping.provider == _GOOGLE
            )
        )
        integration.status = "disconnected"
        integration.sync_cursor = None
        integration.scopes = []
        integration.last_error = None
        await db.flush()
    return DisconnectOut(provider=_GOOGLE, status="disconnected")
