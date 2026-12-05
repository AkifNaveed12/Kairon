from datetime import datetime
from typing import Any
from uuid import UUID

from pydantic import BaseModel, ConfigDict


class JobOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    type: str
    pool: str = "default"
    status: str
    stage: str | None
    result: dict[str, Any] | None
    error: str | None
    attempts: int
    max_attempts: int
    created_at: datetime
    updated_at: datetime


class DeadJobOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    user_id: UUID
    type: str
    pool: str
    error: str | None
    attempts: int
    max_attempts: int
    created_at: datetime
    updated_at: datetime


class JobQueueStatsOut(BaseModel):
    by_pool: dict[str, dict[str, int]]
    expired_leases: int
