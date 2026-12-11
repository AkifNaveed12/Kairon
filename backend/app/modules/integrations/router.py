import html
from datetime import UTC, datetime, timedelta
from typing import Literal
from uuid import UUID

from fastapi import APIRouter, BackgroundTasks, Body, Depends, Query, Request, Response
from fastapi.responses import HTMLResponse
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.config import get_settings
from app.core.database import get_session, get_sessionmaker
from app.core.errors import AppError
from app.core.rate_limit import check_rate, limited
from app.modules.integrations import github_service, notion_service, service, youtube_service
from app.modules.integrations.providers.errors import (
    ProviderUnavailableError,
    ReauthRequiredError,
    ResourceGoneError,
)
from app.modules.integrations.providers.github.adapter import GitHubPort, get_github_adapter
from app.modules.integrations.providers.google_calendar.adapter import GoogleCalendarPort, get_google_calendar_adapter
from app.modules.integrations.providers.notion.adapter import NotionPort, get_notion_adapter
from app.modules.integrations.providers.youtube.adapter import YouTubePort, get_youtube_adapter
from app.modules.integrations.schemas import (
    DisconnectOut,
    GitHubActivityOut,
    GitHubLinkOut,
    GitHubLinksIn,
    GitHubRepoOut,
    GoogleIcalIn,
    GoogleSyncIn,
    GoogleSyncOut,
    IntegrationOut,
    IntegrationsListOut,
    NotionImportIn,
    NotionItemOut,
    OAuthConnectOut,
    SyncQueuedOut,
    TokenConnectIn,
    YouTubeItemOut,
    YouTubeSaveIn,
)
from app.modules.resources.schemas import ResourceOut
from app.workers.runner import process_job_in_background

router = APIRouter(prefix="/integrations", tags=["integrations"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)
GoogleDep = Depends(get_google_calendar_adapter)
GitHubDep = Depends(get_github_adapter)
NotionDep = Depends(get_notion_adapter)
YouTubeDep = Depends(get_youtube_adapter)


@router.get("", response_model=IntegrationsListOut)
async def list_integrations(user: CurrentUser = Reads, db: AsyncSession = Db) -> IntegrationsListOut:
    return await service.list_integrations(db, user.id)


@router.post("/google-calendar/connect", response_model=OAuthConnectOut)
async def connect_google_calendar(
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
    adapter: GoogleCalendarPort = GoogleDep,
) -> OAuthConnectOut:
    return await service.start_google_connect(db, user.id, adapter=adapter)


def _callback_ip(request: Request) -> str:
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        return forwarded.split(",")[0].strip()[:64]
    return request.client.host if request.client else "unknown"


@router.get("/google-calendar/callback", response_model=None)
async def google_calendar_callback(
    request: Request,
    code: str = Query(min_length=1, max_length=1024),
    state: str = Query(min_length=1, max_length=2048),
    adapter: GoogleCalendarPort = GoogleDep,
) -> Response | dict[str, object]:
    """Completes Google OAuth callback via signed single-use state (no client bearer needed in browser redirect)."""
    check_rate("auth", f"cb:{_callback_ip(request)}")
    async with get_sessionmaker().begin() as db:
        out = await service.complete_google_callback(db, code=code, state=state, adapter=adapter)
    if "text/html" in (request.headers.get("accept") or "").lower():
        safe_status = html.escape(out.status)
        return HTMLResponse(
            f"<!doctype html><html><body><h2>Google Calendar {safe_status}</h2>"
            "<p>You can close this window and return to Kairon.</p></body></html>"
        )
    return out.model_dump(mode="json")


@router.post("/google-calendar/sync", response_model=GoogleSyncOut)
async def sync_google_calendar(
    body: GoogleSyncIn = Body(default_factory=GoogleSyncIn),
    user: CurrentUser = Writes,
    adapter: GoogleCalendarPort = GoogleDep,
) -> GoogleSyncOut:
    # Commit connection error/reauthorization state even when Google Calendar is temporarily unavailable.
    async with get_sessionmaker().begin() as db:
        out = await service.sync_google_calendar(db, user.id, body, adapter=adapter)
    if out.status == "reauthorization_required":
        raise AppError(409, "REAUTHORIZATION_REQUIRED", "Google Calendar needs reconnection.")
    return out


@router.post("/google-calendar/ical", response_model=GoogleSyncOut)
async def connect_google_calendar_ical(body: GoogleIcalIn, user: CurrentUser = Writes) -> GoogleSyncOut:
    """Read-only Google Calendar via its secret iCal link: no OAuth consent screen. Later syncs use `/sync`."""
    async with get_sessionmaker().begin() as db:
        return await service.connect_google_ical(db, user.id, body.url)


@router.post("/google-calendar/disconnect", response_model=DisconnectOut)
async def disconnect_google_calendar(
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
    adapter: GoogleCalendarPort = GoogleDep,
) -> DisconnectOut:
    return await service.disconnect_google_calendar(db, user.id, adapter=adapter)


def _callback_page(provider: str, status: str) -> HTMLResponse:
    return HTMLResponse(
        f"<!doctype html><html><body><h2>{html.escape(provider)} {html.escape(status)}</h2>"
        "<p>You can close this window and return to Kairon.</p></body></html>"
    )


@router.post("/github/connect", response_model=OAuthConnectOut)
async def connect_github(
    user: CurrentUser = Writes, db: AsyncSession = Db, adapter: GitHubPort = GitHubDep
) -> OAuthConnectOut:
    return await github_service.start_connect(db, user.id, adapter=adapter)


@router.get("/github/callback", response_model=None)
async def github_callback(
    request: Request,
    code: str = Query(min_length=1, max_length=1024),
    state: str = Query(min_length=1, max_length=2048),
    adapter: GitHubPort = GitHubDep,
) -> Response | dict[str, object]:
    check_rate("auth", f"cb:{_callback_ip(request)}")
    async with get_sessionmaker().begin() as db:
        out = await github_service.complete_callback(db, code=code, state=state, adapter=adapter)
    if "text/html" in (request.headers.get("accept") or "").lower():
        return _callback_page("GitHub", out.status)
    return out.model_dump(mode="json")


@router.get("/github/repos", response_model=list[GitHubRepoOut])
async def github_repos(user: CurrentUser = Reads, adapter: GitHubPort = GitHubDep) -> list[GitHubRepoOut]:
    # Own session so a revoked token's reauthorization state commits even though the request fails.
    async with get_sessionmaker().begin() as db:
        try:
            return await github_service.list_repos(db, user.id, adapter=adapter)
        except AppError as exc:
            if exc.code != "REAUTHORIZATION_REQUIRED":
                raise
            failure = exc
    raise failure


@router.get("/github/links", response_model=list[GitHubLinkOut])
async def github_links(user: CurrentUser = Reads, db: AsyncSession = Db) -> list[GitHubLinkOut]:
    return await github_service.list_links(db, user.id)


@router.put("/github/links", response_model=list[GitHubLinkOut])
async def set_github_links(
    body: GitHubLinksIn, user: CurrentUser = Writes, db: AsyncSession = Db
) -> list[GitHubLinkOut]:
    return await github_service.set_links(db, user.id, body)


@router.post("/github/sync", response_model=SyncQueuedOut, status_code=202)
async def sync_github(background_tasks: BackgroundTasks, user: CurrentUser = Writes) -> SyncQueuedOut:
    """Queues an incremental commit sync (`github.sync` job); poll `GET /jobs/{job_id}`."""
    async with get_sessionmaker().begin() as db:
        out = await github_service.enqueue_sync(db, user.id)
    if out.status == "queued":
        background_tasks.add_task(process_job_in_background, out.job_id)
    return out


@router.get("/github/activity", response_model=GitHubActivityOut)
async def github_activity(
    since: datetime | None = None,
    until: datetime | None = None,
    goal_id: UUID | None = None,
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> GitHubActivityOut:
    start = since or datetime.now(UTC) - timedelta(days=7)
    return await github_service.activity(db, user.id, since=start, until=until, goal_id=goal_id)


@router.post("/github/disconnect", response_model=DisconnectOut)
async def disconnect_github(
    user: CurrentUser = Writes, db: AsyncSession = Db, adapter: GitHubPort = GitHubDep
) -> DisconnectOut:
    return await github_service.disconnect(db, user.id, adapter=adapter)


@router.post("/notion/connect", response_model=OAuthConnectOut)
async def connect_notion(
    user: CurrentUser = Writes, db: AsyncSession = Db, adapter: NotionPort = NotionDep
) -> OAuthConnectOut:
    return await notion_service.start_connect(db, user.id, adapter=adapter)


@router.get("/notion/callback", response_model=None)
async def notion_callback(
    request: Request,
    code: str = Query(min_length=1, max_length=1024),
    state: str = Query(min_length=1, max_length=2048),
    adapter: NotionPort = NotionDep,
) -> Response | dict[str, object]:
    check_rate("auth", f"cb:{_callback_ip(request)}")
    async with get_sessionmaker().begin() as db:
        out = await notion_service.complete_callback(db, code=code, state=state, adapter=adapter)
    if "text/html" in (request.headers.get("accept") or "").lower():
        return _callback_page("Notion", out.status)
    return out.model_dump(mode="json")


@router.get("/notion/items", response_model=list[NotionItemOut])
async def notion_items(user: CurrentUser = Reads, adapter: NotionPort = NotionDep) -> list[NotionItemOut]:
    async with get_sessionmaker().begin() as db:  # commits reauthorization state even though the request fails
        try:
            return await notion_service.list_items(db, user.id, adapter=adapter)
        except AppError as exc:
            if exc.code != "REAUTHORIZATION_REQUIRED":
                raise
            failure = exc
    raise failure


@router.post("/notion/import", response_model=SyncQueuedOut, status_code=202)
async def import_notion(
    body: NotionImportIn, background_tasks: BackgroundTasks, user: CurrentUser = Writes
) -> SyncQueuedOut:
    """Queues a `notion.import` job; poll `GET /jobs/{job_id}` for the counts and missing ids."""
    async with get_sessionmaker().begin() as db:
        out = await notion_service.enqueue_import(db, user.id, body)
    background_tasks.add_task(process_job_in_background, out.job_id)
    return out


@router.post("/notion/disconnect", response_model=DisconnectOut)
async def disconnect_notion(
    user: CurrentUser = Writes, db: AsyncSession = Db, adapter: NotionPort = NotionDep
) -> DisconnectOut:
    return await notion_service.disconnect(db, user.id, adapter=adapter)


@router.get("/youtube/search", response_model=list[YouTubeItemOut])
async def youtube_search(
    q: str = Query(min_length=2, max_length=200),
    kind: Literal["video", "playlist"] | None = None,
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
    adapter: YouTubePort = YouTubeDep,
) -> list[YouTubeItemOut]:
    return await youtube_service.search(db, user.id, q, kind, adapter=adapter)


@router.get("/youtube/metadata", response_model=YouTubeItemOut)
async def youtube_metadata(
    url: str = Query(min_length=1, max_length=2100),
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
    adapter: YouTubePort = YouTubeDep,
) -> YouTubeItemOut:
    meta = await youtube_service.metadata(db, url, adapter=adapter, user_id=user.id)
    return YouTubeItemOut(**meta.to_json(), url=meta.url)


@router.post("/youtube/resources", response_model=ResourceOut)
async def save_youtube_resource(
    body: YouTubeSaveIn,
    response: Response,
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
    adapter: YouTubePort = YouTubeDep,
) -> ResourceOut:
    """201 with the new resource, or 200 with the one already saved for this video/playlist."""
    out, created = await youtube_service.save(db, user.id, body, adapter=adapter)
    response.status_code = 201 if created else 200
    return out


@router.post("/youtube/resources/{resource_id}/enrich", response_model=ResourceOut)
async def enrich_youtube_resource(
    resource_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db, adapter: YouTubePort = YouTubeDep
) -> ResourceOut:
    return await youtube_service.enrich(db, user.id, resource_id, adapter=adapter)


_LABELS = {"notion": "Notion", "github": "GitHub", "youtube": "YouTube"}


@router.post("/{provider}/token", response_model=IntegrationOut)
async def connect_with_token(
    provider: Literal["notion", "github", "youtube"],
    body: TokenConnectIn = Body(default_factory=TokenConnectIn),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
    notion: NotionPort = NotionDep,
    github: GitHubPort = GitHubDep,
    youtube: YouTubePort = YouTubeDep,
) -> IntegrationOut:
    """Connect with a pasted key instead of OAuth; the key is checked with the provider, then stored encrypted."""
    shared = provider == "notion" and not body.token
    token = (body.token or "").strip() or (get_settings().notion_api_token if shared else "")
    if not token:
        msg = "The shared Notion workspace isn't set up on this server." if shared else "Paste a key first."
        raise AppError(422, "VALIDATION_ERROR", msg, {"token": msg})
    try:
        if provider == "notion":
            await notion.search(token)
        elif provider == "github":
            await github.list_repos(token)
        else:
            await youtube.lookup(token, "video", "jNQXAC9IVRw")  # 1 quota unit
    except ResourceGoneError:
        pass  # the key works; the sample item just isn't visible to it
    except (ReauthRequiredError, ProviderUnavailableError) as exc:
        raise AppError(422, "INVALID_TOKEN", f"{_LABELS[provider]} didn't accept that key. {exc}") from exc
    return await service.connect_with_token(db, user.id, provider, token, "Kairon demo workspace" if shared else None)
