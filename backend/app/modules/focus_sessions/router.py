from typing import Any
from uuid import UUID

from fastapi import APIRouter, Body, Depends, Header, Request
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.focus_sessions import service
from app.modules.focus_sessions.models import FocusSession
from app.modules.focus_sessions.schemas import (
    FocusFinish,
    FocusNoteUpdate,
    FocusSessionOut,
    FocusStart,
)
from app.shared.pagination import PageParams, page_params
from app.shared.sync import resolve_expected_version, run_idempotent

router = APIRouter(prefix="/focus-sessions", tags=["focus-sessions"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("")
async def list_focus_sessions(
    task_id: UUID | None = None,
    params: PageParams = Depends(page_params),
    user: CurrentUser = Reads,
    db: AsyncSession = Db,
) -> dict[str, Any]:
    return await service.list_sessions(db, user.id, params, task_id=task_id)


@router.post("", status_code=201, response_model=FocusSessionOut)
async def start_focus_session(
    body: FocusStart,
    request: Request,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="POST",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=201,
        fn=lambda: service.start_session(db, user.id, body),
        serialize=lambda s: FocusSessionOut.model_validate(s).model_dump(mode="json"),
    )


@router.get("/{session_id}", response_model=FocusSessionOut)
async def get_focus_session(session_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> FocusSession:
    return await service.get_session_row(db, user.id, session_id)


@router.patch("/{session_id}", response_model=FocusSessionOut)
async def update_focus_note(
    session_id: UUID,
    body: FocusNoteUpdate,
    request: Request,
    if_match: str | None = Header(default=None, alias="If-Match"),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    expected = resolve_expected_version(body.version, if_match)
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="PATCH",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=200,
        fn=lambda: service.update_note(db, user.id, session_id, body, expected_version=expected),
        serialize=lambda s: FocusSessionOut.model_validate(s).model_dump(mode="json"),
    )


@router.post("/{session_id}/pause", response_model=FocusSessionOut)
async def pause_focus_session(session_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> FocusSession:
    return await service.pause_session(db, user.id, session_id)


@router.post("/{session_id}/resume", response_model=FocusSessionOut)
async def resume_focus_session(session_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> FocusSession:
    return await service.resume_session(db, user.id, session_id)


@router.post("/{session_id}/finish")
async def finish_focus_session(
    session_id: UUID,
    request: Request,
    body: FocusFinish = Body(default_factory=FocusFinish),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
) -> Any:
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="POST",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=200,
        fn=lambda: service.finish_session(db, user.id, session_id, body),
    )
