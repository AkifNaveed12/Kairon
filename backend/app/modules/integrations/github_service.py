"""Phase 16 — GitHub: connect, repo→goal links, incremental commit sync as activity evidence (planning.md §31)."""

from datetime import UTC, datetime, timedelta
from uuid import UUID

from sqlalchemy import delete, func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.errors import AppError
from app.modules.goals import service as goals_service
from app.modules.integrations.models import GitHubRepoLink, Integration, IntegrationToken
from app.modules.integrations.providers.errors import (
    ProviderUnavailableError,
    ReauthRequiredError,
    ResourceGoneError,
)
from app.modules.integrations.providers.github.adapter import GitHubPort
from app.modules.integrations.providers.google_calendar.adapter import OAuthTokenBundle
from app.modules.integrations.schemas import (
    DisconnectOut,
    GitHubActivityOut,
    GitHubCommitOut,
    GitHubLinkOut,
    GitHubLinksIn,
    GitHubRepoOut,
    GitHubSyncOut,
    IntegrationOut,
    OAuthConnectOut,
    SyncQueuedOut,
)
from app.modules.integrations.security import (
    consume_oauth_state,
    create_oauth_state,
    decrypt_token,
    generate_pkce_pair,
)
from app.modules.integrations.service import PASTED, _get_or_create_integration, _store_tokens
from app.modules.jobs import service as jobs_service
from app.modules.jobs.models import Job
from app.modules.notifications import service as notifications_service
from app.modules.progress.models import ActivityRecord

PROVIDER = "github"
JOB_TYPE = "github.sync"
FIRST_SYNC_DAYS = 30
OVERLAP = timedelta(hours=1)  # re-read the edge of the last window; duplicates are dropped by the unique index


def _config() -> tuple[str, str, str]:
    s = get_settings()
    if not (s.github_oauth_client_id and s.github_oauth_client_secret and s.github_oauth_redirect_uri):
        raise AppError(503, "INTEGRATION_NOT_CONFIGURED", "GitHub integration is not configured on this server.")
    return s.github_oauth_client_id, s.github_oauth_client_secret, s.github_oauth_redirect_uri


async def _integration(db: AsyncSession, user_id: UUID) -> Integration | None:
    return (
        await db.execute(select(Integration).where(Integration.user_id == user_id, Integration.provider == PROVIDER))
    ).scalar_one_or_none()


async def _connected(db: AsyncSession, user_id: UUID) -> tuple[Integration, str]:
    integration = await _integration(db, user_id)
    if integration is None or integration.status in {"disconnected", "pending"}:
        raise AppError(409, "INTEGRATION_NOT_CONNECTED", "Connect GitHub first.")
    if integration.status == "reauthorization_required":
        raise AppError(409, "REAUTHORIZATION_REQUIRED", "GitHub needs reconnection.")
    tok = (
        await db.execute(select(IntegrationToken).where(IntegrationToken.integration_id == integration.id))
    ).scalar_one_or_none()
    if tok is None:
        integration.status = "reauthorization_required"
        await db.flush()
        raise AppError(409, "REAUTHORIZATION_REQUIRED", "GitHub needs reconnection.")
    return integration, decrypt_token(tok.encrypted_access_token)


async def start_connect(db: AsyncSession, user_id: UUID, *, adapter: GitHubPort) -> OAuthConnectOut:
    client_id, _, redirect_uri = _config()
    integration = await _get_or_create_integration(db, user_id, PROVIDER)
    if integration.status in {"disconnected", "reauthorization_required", "error"}:
        integration.status = "pending"
        integration.last_error = None
        await db.flush()
    verifier, challenge = generate_pkce_pair()
    state = create_oauth_state(user_id, PROVIDER, verifier)
    url = adapter.build_authorize_url(
        client_id=client_id, redirect_uri=redirect_uri, state=state, code_challenge=challenge
    )
    return OAuthConnectOut(authorization_url=url, state=state)


async def complete_callback(db: AsyncSession, *, code: str, state: str, adapter: GitHubPort) -> IntegrationOut:
    user_id, verifier = await consume_oauth_state(db, state, PROVIDER)
    client_id, client_secret, redirect_uri = _config()
    integration = await _get_or_create_integration(db, user_id, PROVIDER)
    try:
        token = await adapter.exchange_code(
            client_id=client_id,
            client_secret=client_secret,
            redirect_uri=redirect_uri,
            code=code,
            code_verifier=verifier,
        )
    except (ReauthRequiredError, ProviderUnavailableError) as exc:
        integration.status = "disconnected" if integration.status == "pending" else "error"
        integration.last_error = str(exc)[:500]
        await db.flush()
        raise AppError(502, "GITHUB_OAUTH_FAILED", str(exc)) from exc
    await _store_tokens(
        db, integration, OAuthTokenBundle(token.access_token, None, None, token.scopes, account_id=token.login)
    )
    integration.status = "connected"
    integration.scopes = token.scopes
    integration.external_account_id = token.login[:160]
    integration.last_error = None
    await db.flush()
    return IntegrationOut(
        provider=PROVIDER,
        status=integration.status,
        external_account_id=integration.external_account_id,
        scopes=list(integration.scopes),
        last_synced_at=integration.last_sync_at,
    )


async def _mark(db: AsyncSession, integration: Integration, status: str, error: str) -> None:
    integration.status = status
    integration.last_error = error[:500]
    await db.flush()
    if status == "reauthorization_required":
        await notifications_service.notify_reauth(db, integration.user_id, PROVIDER, "GitHub")


async def list_repos(db: AsyncSession, user_id: UUID, *, adapter: GitHubPort) -> list[GitHubRepoOut]:
    integration, token = await _connected(db, user_id)
    try:
        repos = await adapter.list_repos(token)
    except ReauthRequiredError as exc:
        await _mark(db, integration, "reauthorization_required", str(exc))
        raise AppError(409, "REAUTHORIZATION_REQUIRED", "GitHub needs reconnection.") from exc
    except ProviderUnavailableError as exc:
        raise AppError(503, "PROVIDER_UNAVAILABLE", str(exc)) from exc
    return [GitHubRepoOut(full_name=r.full_name, private=r.private, pushed_at=r.pushed_at) for r in repos]


async def list_links(db: AsyncSession, user_id: UUID) -> list[GitHubLinkOut]:
    rows = (
        await db.execute(
            select(GitHubRepoLink)
            .where(GitHubRepoLink.user_id == user_id)
            .order_by(GitHubRepoLink.goal_id, GitHubRepoLink.repo_full_name)
        )
    ).scalars()
    return [GitHubLinkOut(goal_id=r.goal_id, repo_full_name=r.repo_full_name) for r in rows]


async def set_links(db: AsyncSession, user_id: UUID, body: GitHubLinksIn) -> list[GitHubLinkOut]:
    """Replaces the goal's linked repositories. The goal must be the caller's (404 otherwise)."""
    await goals_service.get_goal(db, user_id, body.goal_id)
    await db.execute(
        delete(GitHubRepoLink).where(GitHubRepoLink.user_id == user_id, GitHubRepoLink.goal_id == body.goal_id)
    )
    db.add_all(
        GitHubRepoLink(user_id=user_id, goal_id=body.goal_id, repo_full_name=r) for r in dict.fromkeys(body.repos)
    )
    await db.flush()
    return await list_links(db, user_id)


async def enqueue_sync(db: AsyncSession, user_id: UUID) -> SyncQueuedOut:
    """One pending sync per user: a second request while one is queued/running returns the same job."""
    await _connected(db, user_id)
    pending = (
        await db.execute(
            select(Job)
            .where(Job.user_id == user_id, Job.type == JOB_TYPE, Job.status.in_(("queued", "running")))
            .order_by(Job.created_at.desc())
            .limit(1)
        )
    ).scalar_one_or_none()
    job = pending or await jobs_service.enqueue(db, user_id, JOB_TYPE, {})
    return SyncQueuedOut(job_id=job.id, status=job.status)


async def sync(db: AsyncSession, user_id: UUID, *, adapter: GitHubPort, now: datetime | None = None) -> GitHubSyncOut:
    """Pulls the user's own commits from linked repos since the last sync into `activity_records`."""
    integration, token = await _connected(db, user_id)
    now = now or datetime.now(UTC)
    since = (integration.last_sync_at - OVERLAP) if integration.last_sync_at else now - timedelta(days=FIRST_SYNC_DAYS)
    goal_by_repo: dict[str, UUID] = {}
    for link in (
        await db.execute(
            select(GitHubRepoLink).where(GitHubRepoLink.user_id == user_id).order_by(GitHubRepoLink.created_at)
        )
    ).scalars():
        goal_by_repo.setdefault(link.repo_full_name, link.goal_id)  # a repo on several goals counts for the first

    imported, missing = 0, []
    login = integration.external_account_id or ""
    try:
        for repo, goal_id in goal_by_repo.items():
            try:
                commits = await adapter.list_commits(token, repo=repo, author=login, since=since)
            except ResourceGoneError:
                missing.append(repo)  # deleted, renamed or private now: keep the link, report it
                continue
            if not commits:
                continue
            result = await db.execute(
                insert(ActivityRecord)
                .values(
                    [
                        {
                            "user_id": user_id,
                            "goal_id": goal_id,
                            "activity_type": "github_commit",
                            "provider": PROVIDER,
                            "external_id": f"{repo}@{c.sha}",
                            "occurred_at": c.committed_at,
                            "metadata": {"repo": repo, "message": c.message, "url": c.url},
                        }
                        for c in commits
                    ]
                )
                .on_conflict_do_nothing(
                    index_elements=["user_id", "provider", "external_id"],
                    index_where=ActivityRecord.external_id.is_not(None),
                )
                .returning(ActivityRecord.id)
            )
            imported += len(result.all())
    except ReauthRequiredError as exc:
        await _mark(db, integration, "reauthorization_required", str(exc))
        return GitHubSyncOut(status="reauthorization_required", imported=imported)
    except ProviderUnavailableError as exc:
        await _mark(db, integration, "error", str(exc))
        return GitHubSyncOut(status="error", imported=imported)

    integration.status = "connected"
    integration.last_sync_at = now
    integration.last_error = f"Not found on GitHub: {', '.join(missing)}"[:500] if missing else None
    await db.flush()
    return GitHubSyncOut(status="completed", imported=imported, missing_repos=missing)


async def activity(
    db: AsyncSession, user_id: UUID, *, since: datetime, until: datetime | None, goal_id: UUID | None
) -> GitHubActivityOut:
    filters = [
        ActivityRecord.user_id == user_id,
        ActivityRecord.provider == PROVIDER,
        ActivityRecord.occurred_at >= since,
    ]
    if until is not None:
        filters.append(ActivityRecord.occurred_at < until)
    if goal_id is not None:
        filters.append(ActivityRecord.goal_id == goal_id)
    count = (await db.execute(select(func.count()).where(*filters))).scalar_one()
    repo = ActivityRecord.metadata_["repo"].astext
    repos = [r for (r,) in await db.execute(select(repo).where(*filters).group_by(repo).order_by(repo))]
    recent = (
        await db.execute(select(ActivityRecord).where(*filters).order_by(ActivityRecord.occurred_at.desc()).limit(10))
    ).scalars()
    return GitHubActivityOut(
        commit_count=count,
        repos=repos,
        recent=[
            GitHubCommitOut(
                repo=str(a.metadata_.get("repo", "")),
                message=str(a.metadata_.get("message", "")),
                occurred_at=a.occurred_at or a.created_at,
                url=a.metadata_.get("url") or None,
            )
            for a in recent
        ],
    )


async def disconnect(db: AsyncSession, user_id: UUID, *, adapter: GitHubPort) -> DisconnectOut:
    """Revokes the grant and deletes tokens and repo links. Past commit evidence stays in the user's history."""
    integration = await _integration(db, user_id)
    if integration is not None:
        tok = (
            await db.execute(select(IntegrationToken).where(IntegrationToken.integration_id == integration.id))
        ).scalar_one_or_none()
        if tok is not None:
            s = get_settings()
            if s.github_oauth_client_id and s.github_oauth_client_secret and PASTED not in (integration.scopes or []):
                try:
                    await adapter.revoke(
                        client_id=s.github_oauth_client_id,
                        client_secret=s.github_oauth_client_secret,
                        access_token=decrypt_token(tok.encrypted_access_token),
                    )
                except AppError:
                    pass
            await db.execute(delete(IntegrationToken).where(IntegrationToken.id == tok.id))
        await db.execute(delete(GitHubRepoLink).where(GitHubRepoLink.user_id == user_id))
        integration.status = "disconnected"
        integration.scopes = []
        integration.last_error = None
        await db.flush()
    return DisconnectOut(provider=PROVIDER, status="disconnected")
