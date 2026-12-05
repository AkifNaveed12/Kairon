from typing import Any
from uuid import UUID

from fastapi import APIRouter, Body, Depends, File, Form, Header, Request, UploadFile
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.ai import service
from app.modules.ai.providers.router import ModelRouter, get_model_router
from app.modules.ai.schemas.voice import (
    ProposalConfirmIn,
    ProposalOut,
    VoiceParseIn,
    VoiceTranscribeOut,
)
from app.shared.sync import run_idempotent

router = APIRouter(prefix="/ai", tags=["ai"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)
RouterDep = Depends(get_model_router)


@router.post("/voice/transcribe", response_model=VoiceTranscribeOut)
async def transcribe_voice(
    file: UploadFile = File(...),
    duration_seconds: float | None = Form(default=None),
    language: str | None = Form(default=None, max_length=16),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
    ai_router: ModelRouter = RouterDep,
) -> VoiceTranscribeOut:
    return await service.transcribe_voice(
        db,
        user.id,
        file,
        router=ai_router,
        duration_seconds=duration_seconds,
        language=language,
    )


@router.post("/voice/parse")
async def parse_voice_intent(
    body: VoiceParseIn,
    request: Request,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key", max_length=128),
    user: CurrentUser = Writes,
    db: AsyncSession = Db,
    ai_router: ModelRouter = RouterDep,
) -> Any:
    return await run_idempotent(
        db,
        user_id=user.id,
        idempotency_key=idempotency_key,
        method="POST",
        path=request.url.path,
        payload=body.model_dump(mode="json", exclude_unset=True),
        status_code=200,
        fn=lambda: service.parse_voice_intent(db, user.id, body, router=ai_router),
    )


@router.get("/proposals/{proposal_id}", response_model=ProposalOut)
async def get_proposal(proposal_id: UUID, user: CurrentUser = Reads, db: AsyncSession = Db) -> ProposalOut:
    return await service.get_proposal(db, user.id, proposal_id)


@router.post("/proposals/{proposal_id}/confirm")
async def confirm_proposal(
    proposal_id: UUID,
    request: Request,
    body: ProposalConfirmIn = Body(default_factory=ProposalConfirmIn),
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
        fn=lambda: service.confirm_proposal(db, user.id, proposal_id, body),
    )


@router.post("/proposals/{proposal_id}/reject", response_model=ProposalOut)
async def reject_proposal(proposal_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> ProposalOut:
    return await service.reject_proposal(db, user.id, proposal_id)
