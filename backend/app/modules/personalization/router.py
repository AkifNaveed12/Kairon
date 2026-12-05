from uuid import UUID

from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.auth import CurrentUser
from app.core.database import get_session
from app.core.rate_limit import limited
from app.modules.personalization import service
from app.modules.personalization.schemas import (
    PersonalizationSettingsIn,
    PersonalizationStateOut,
    ProposalDecisionOut,
)

router = APIRouter(prefix="/personalization", tags=["personalization"])
Reads = Depends(limited("reads"))
Writes = Depends(limited("writes"))
Db = Depends(get_session)


@router.get("", response_model=PersonalizationStateOut)
async def get_personalization(user: CurrentUser = Reads, db: AsyncSession = Db) -> PersonalizationStateOut:
    return await service.get_state(db, user.id)


@router.post("/recompute", response_model=PersonalizationStateOut)
async def recompute_personalization(user: CurrentUser = Writes, db: AsyncSession = Db) -> PersonalizationStateOut:
    return await service.recompute(db, user.id)


@router.patch("/settings", response_model=PersonalizationStateOut)
async def update_personalization_settings(
    body: PersonalizationSettingsIn, user: CurrentUser = Writes, db: AsyncSession = Db
) -> PersonalizationStateOut:
    return await service.set_enabled(db, user.id, enabled=body.enabled)


@router.post("/proposals/{proposal_id}/accept", response_model=ProposalDecisionOut)
async def accept_proposal(proposal_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> ProposalDecisionOut:
    return await service.decide_proposal(db, user.id, proposal_id, accept=True)


@router.post("/proposals/{proposal_id}/reject", response_model=ProposalDecisionOut)
async def reject_proposal(proposal_id: UUID, user: CurrentUser = Writes, db: AsyncSession = Db) -> ProposalDecisionOut:
    return await service.decide_proposal(db, user.id, proposal_id, accept=False)
