"""Phase 18 — Notion: connect, list shared items, import pages → resources and database rows → tasks (planning.md §33).

Kairon works fully without Notion: imports are copies, deduplicated by Notion id through `integration_imports`.
"""

from datetime import UTC, datetime
from typing import Any
from uuid import UUID

from pydantic import ValidationError
from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.errors import AppError
from app.modules.goals import service as goals_service
from app.modules.integrations.models import Integration, IntegrationImport, IntegrationToken
from app.modules.integrations.providers.errors import (
    ProviderUnavailableError,
    ReauthRequiredError,
    ResourceGoneError,
)
from app.modules.integrations.providers.google_calendar.adapter import OAuthTokenBundle
from app.modules.integrations.providers.notion.adapter import NotionItem, NotionPort
from app.modules.integrations.schemas import (
    DisconnectOut,
    IntegrationOut,
    NotionImportIn,
    NotionImportOut,
    NotionItemOut,
    OAuthConnectOut,
    SyncQueuedOut,
)
from app.modules.integrations.security import consume_oauth_state, create_oauth_state, decrypt_token
from app.modules.integrations.service import PASTED, _get_or_create_integration, _store_tokens
from app.modules.jobs import service as jobs_service
from app.modules.notifications import service as notifications_service
from app.modules.resources import service as resources_service
from app.modules.resources.models import Resource
from app.modules.resources.schemas import ResourceCreate
from app.modules.tasks import service as tasks_service
from app.modules.tasks.models import Task
from app.modules.tasks.schemas import TaskCreate

PROVIDER = "notion"
JOB_TYPE = "notion.import"


def _config() -> tuple[str, str, str]:
    s = get_settings()
    if not (s.notion_oauth_client_id and s.notion_oauth_client_secret and s.notion_oauth_redirect_uri):
        raise AppError(503, "INTEGRATION_NOT_CONFIGURED", "Notion integration is not configured on this server.")
    return s.notion_oauth_client_id, s.notion_oauth_client_secret, s.notion_oauth_redirect_uri


async def _integration(db: AsyncSession, user_id: UUID) -> Integration | None:
    return (
        await db.execute(select(Integration).where(Integration.user_id == user_id, Integration.provider == PROVIDER))
    ).scalar_one_or_none()


async def _connected(db: AsyncSession, user_id: UUID) -> tuple[Integration, str]:
    integration = await _integration(db, user_id)
    if integration is None or integration.status in {"disconnected", "pending"}:
        raise AppError(409, "INTEGRATION_NOT_CONNECTED", "Connect Notion first.")
    tok = (
        await db.execute(select(IntegrationToken).where(IntegrationToken.integration_id == integration.id))
    ).scalar_one_or_none()
    if integration.status == "reauthorization_required" or tok is None:
        raise AppError(409, "REAUTHORIZATION_REQUIRED", "Notion needs reconnection.")
    return integration, decrypt_token(tok.encrypted_access_token)


async def _mark(db: AsyncSession, integration: Integration, status: str, error: str | None) -> None:
    integration.status = status
    integration.last_error = error[:500] if error else None
    await db.flush()
    if status == "reauthorization_required":
        await notifications_service.notify_reauth(db, integration.user_id, PROVIDER, "Notion")


async def start_connect(db: AsyncSession, user_id: UUID, *, adapter: NotionPort) -> OAuthConnectOut:
    client_id, _, redirect_uri = _config()
    integration = await _get_or_create_integration(db, user_id, PROVIDER)
    if integration.status in {"disconnected", "reauthorization_required", "error"}:
        await _mark(db, integration, "pending", None)
    state = create_oauth_state(user_id, PROVIDER, "")  # Notion has no PKCE; the signed single-use state still applies
    url = adapter.build_authorize_url(client_id=client_id, redirect_uri=redirect_uri, state=state)
    return OAuthConnectOut(authorization_url=url, state=state)


async def complete_callback(db: AsyncSession, *, code: str, state: str, adapter: NotionPort) -> IntegrationOut:
    user_id, _ = await consume_oauth_state(db, state, PROVIDER)
    client_id, client_secret, redirect_uri = _config()
    integration = await _get_or_create_integration(db, user_id, PROVIDER)
    try:
        token = await adapter.exchange_code(
            client_id=client_id, client_secret=client_secret, redirect_uri=redirect_uri, code=code
        )
    except (ReauthRequiredError, ProviderUnavailableError) as exc:
        await _mark(db, integration, "disconnected" if integration.status == "pending" else "error", str(exc))
        raise AppError(502, "NOTION_OAUTH_FAILED", str(exc)) from exc
    await _store_tokens(db, integration, OAuthTokenBundle(token.access_token, None, None, []))
    integration.external_account_id = token.workspace
    integration.scopes = []
    await _mark(db, integration, "connected", None)
    return IntegrationOut(provider=PROVIDER, status="connected", external_account_id=token.workspace)


async def list_items(db: AsyncSession, user_id: UUID, *, adapter: NotionPort) -> list[NotionItemOut]:
    integration, token = await _connected(db, user_id)
    try:
        items = await adapter.search(token)
    except ReauthRequiredError as exc:
        await _mark(db, integration, "reauthorization_required", str(exc))
        raise AppError(409, "REAUTHORIZATION_REQUIRED", "Notion needs reconnection.") from exc
    except ProviderUnavailableError as exc:
        raise AppError(503, "PROVIDER_UNAVAILABLE", str(exc)) from exc
    imported = set(
        (
            await db.execute(
                select(IntegrationImport.external_id).where(
                    IntegrationImport.user_id == user_id, IntegrationImport.provider == PROVIDER
                )
            )
        ).scalars()
    )
    return [
        NotionItemOut(id=i.id, kind=i.kind, title=i.title, url=i.url, edited_at=i.edited_at, imported=i.id in imported)
        for i in items
    ]


async def enqueue_import(db: AsyncSession, user_id: UUID, body: NotionImportIn) -> SyncQueuedOut:
    await _connected(db, user_id)
    if body.goal_id is not None:
        await goals_service.get_goal(db, user_id, body.goal_id)
    job = await jobs_service.enqueue(db, user_id, JOB_TYPE, body.model_dump(mode="json"))
    return SyncQueuedOut(job_id=job.id, status=job.status)


def _resource_body(item: NotionItem, goal_id: UUID | None) -> ResourceCreate:
    fields: dict[str, Any] = {
        "title": item.title,
        "type": "docs",
        "goal_ids": [goal_id] if goal_id else [],
        "metadata": {"source": PROVIDER},
    }
    try:
        return ResourceCreate(**fields, url=item.url)
    except ValidationError:
        return ResourceCreate(**fields)  # keep the page even if Notion sent a URL we refuse to store


async def _upsert(
    db: AsyncSession,
    user_id: UUID,
    item: NotionItem,
    target_type: str,
    goal_id: UUID | None,
    known: dict[str, IntegrationImport],
) -> str:
    """created | updated | unchanged. A re-import refreshes the title (and due date); local edits elsewhere stay."""
    mapping = known.get(item.id)
    if mapping is not None and mapping.target_type == target_type:
        if target_type == "resource":
            res = (
                await db.execute(select(Resource).where(Resource.id == mapping.target_id, Resource.user_id == user_id))
            ).scalar_one_or_none()
            if res is not None:
                mapping.external_edited_at = item.edited_at
                if res.title == item.title:
                    return "unchanged"
                res.title = item.title
                return "updated"
        else:
            task = (
                await db.execute(select(Task).where(Task.id == mapping.target_id, Task.user_id == user_id))
            ).scalar_one_or_none()
            if task is not None:
                mapping.external_edited_at = item.edited_at
                if task.title == item.title and task.deadline == item.due:
                    return "unchanged"
                task.title, task.deadline, task.version = item.title, item.due, task.version + 1
                return "updated"
    # New, or the user deleted the earlier copy: create it (again).
    if target_type == "resource":
        target_id = (await resources_service.create_resource(db, user_id, _resource_body(item, goal_id))).id
    else:
        body = TaskCreate(title=item.title, goal_id=goal_id, deadline=item.due)
        target_id = (await tasks_service.create_task(db, user_id, body, replan=False)).id
    if mapping is None:
        mapping = IntegrationImport(user_id=user_id, provider=PROVIDER, external_id=item.id, target_type=target_type)
        db.add(mapping)
        known[item.id] = mapping
    mapping.target_type, mapping.target_id, mapping.external_edited_at = target_type, target_id, item.edited_at
    await db.flush()
    return "created"


async def run_import(
    db: AsyncSession, user_id: UUID, payload: dict[str, Any], *, adapter: NotionPort
) -> NotionImportOut:
    body = NotionImportIn.model_validate(payload)
    try:
        integration, token = await _connected(db, user_id)
    except AppError as exc:
        return NotionImportOut(status="reauthorization_required" if exc.code == "REAUTHORIZATION_REQUIRED" else "error")
    known = {
        m.external_id: m
        for m in (
            await db.execute(
                select(IntegrationImport).where(
                    IntegrationImport.user_id == user_id, IntegrationImport.provider == PROVIDER
                )
            )
        ).scalars()
    }
    out = NotionImportOut(status="completed")
    tasks_touched = False
    try:
        for sel in body.items:
            try:
                items = (
                    [await adapter.get_page(token, sel.id)]
                    if sel.kind == "page"
                    else await adapter.query_database(token, sel.id)
                )
            except ResourceGoneError:
                out.missing.append(sel.id)  # deleted, or no longer shared with Kairon
                continue
            for item in items:
                # Selected pages become resources; rows of a selected database (pages too) become tasks.
                target = "resource" if sel.kind == "page" else "task"
                result = await _upsert(db, user_id, item, target, body.goal_id, known)
                setattr(out, result, getattr(out, result) + 1)
                tasks_touched |= sel.kind == "database" and result != "unchanged"
    except ReauthRequiredError as exc:
        await _mark(db, integration, "reauthorization_required", str(exc))
        out.status = "reauthorization_required"
    except ProviderUnavailableError as exc:
        await _mark(db, integration, "error", str(exc))
        out.status = "error"
    else:
        integration.last_sync_at = datetime.now(UTC)
        await _mark(
            db, integration, "connected", f"No longer shared: {len(out.missing)} item(s)" if out.missing else None
        )
    if tasks_touched:
        from app.modules.rescheduling import service as rescheduling_service

        await rescheduling_service.trigger_for_mutation(
            db, user_id, reason="task_created", trigger_label="imported tasks from Notion"
        )
    return out


async def disconnect(db: AsyncSession, user_id: UUID, *, adapter: NotionPort) -> DisconnectOut:
    """Revokes access and deletes the token. Imported resources/tasks stay; they are the user's copies."""
    integration = await _integration(db, user_id)
    if integration is not None:
        tok = (
            await db.execute(select(IntegrationToken).where(IntegrationToken.integration_id == integration.id))
        ).scalar_one_or_none()
        if tok is not None:
            s = get_settings()
            if s.notion_oauth_client_id and s.notion_oauth_client_secret and PASTED not in (integration.scopes or []):
                await adapter.revoke(
                    client_id=s.notion_oauth_client_id,
                    client_secret=s.notion_oauth_client_secret,
                    access_token=decrypt_token(tok.encrypted_access_token),
                )
            await db.execute(delete(IntegrationToken).where(IntegrationToken.id == tok.id))
        integration.scopes = []
        await _mark(db, integration, "disconnected", None)
    return DisconnectOut(provider=PROVIDER, status="disconnected")
