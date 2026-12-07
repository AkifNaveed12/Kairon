from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

AllowedMime = Literal[
    "application/pdf",
    "image/png",
    "image/jpeg",
    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    "text/csv",
]


class SignedUploadIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    filename: str = Field(min_length=1, max_length=255)
    mime: AllowedMime
    size: int = Field(ge=1, le=10 * 1024 * 1024)
    sha256: str = Field(min_length=64, max_length=64)

    @field_validator("sha256")
    @classmethod
    def _hex64(cls, v: str) -> str:
        lower = v.lower()
        if any(c not in "0123456789abcdef" for c in lower):
            raise ValueError("sha256 must be a 64-character hex string.")
        return lower


class SignedUploadOut(BaseModel):
    file_id: UUID
    storage_path: str
    upload_url: str | None = None
    token: str | None = None
    expires_in: int = 60
    deduplicated: bool = False
    existing_import_id: UUID | None = None


class SignedDownloadOut(BaseModel):
    file_id: UUID
    signed_url: str
    expires_in: int


class FileOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    mime: str
    size: int
    sha256: str
    status: str
    created_at: datetime
