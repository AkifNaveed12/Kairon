from typing import Protocol
from urllib.parse import quote

import httpx

from app.core.config import get_settings
from app.core.errors import AppError


class PrivateStorageClient(Protocol):
    async def create_signed_upload_url(self, bucket: str, path: str) -> tuple[str, str | None]: ...
    async def upload_with_signed_url(self, signed_url: str, data: bytes, *, mime: str) -> None: ...
    async def create_signed_download_url(self, bucket: str, path: str, *, expires_in: int) -> str: ...
    async def download_bytes(self, bucket: str, path: str, *, max_bytes: int) -> bytes: ...
    async def delete_objects(self, bucket: str, paths: list[str]) -> None: ...


class SupabaseStorageClient:
    """Private Supabase Storage helper using short-lived signed URLs and service-role admin calls."""

    def __init__(self, *, supabase_url: str, service_role_key: str, timeout: float = 20.0) -> None:
        self._base = supabase_url.rstrip("/")
        self._key = service_role_key
        self._timeout = timeout

    def _headers(self) -> dict[str, str]:
        return {"apikey": self._key, "Authorization": f"Bearer {self._key}"}

    def _abs_url(self, maybe_rel: str) -> str:
        if maybe_rel.startswith("http"):
            return maybe_rel
        prefix = "/storage/v1" if not maybe_rel.startswith("/storage/v1") else ""
        return f"{self._base}{prefix}{maybe_rel if maybe_rel.startswith('/') else '/' + maybe_rel}"

    async def create_signed_upload_url(self, bucket: str, path: str) -> tuple[str, str | None]:
        encoded_path = quote(path, safe="/")
        url = f"{self._base}/storage/v1/object/upload/sign/{bucket}/{encoded_path}"
        async with httpx.AsyncClient(timeout=self._timeout) as client:
            resp = await client.post(url, headers=self._headers(), json={})
        if resp.status_code >= 400:
            raise AppError(502, "STORAGE_UNAVAILABLE", "Could not prepare upload URL.")
        data = resp.json()
        return self._abs_url(str(data["url"])), data.get("token")

    async def upload_with_signed_url(self, signed_url: str, data: bytes, *, mime: str) -> None:
        async with httpx.AsyncClient(timeout=self._timeout) as client:
            resp = await client.put(signed_url, content=data, headers={"Content-Type": mime, "x-upsert": "true"})
        if resp.status_code >= 400:
            raise AppError(502, "STORAGE_UNAVAILABLE", "Failed to store uploaded file.")

    async def create_signed_download_url(self, bucket: str, path: str, *, expires_in: int) -> str:
        encoded_path = quote(path, safe="/")
        url = f"{self._base}/storage/v1/object/sign/{bucket}/{encoded_path}"
        async with httpx.AsyncClient(timeout=self._timeout) as client:
            resp = await client.post(url, headers=self._headers(), json={"expiresIn": expires_in})
        if resp.status_code >= 400:
            raise AppError(502, "STORAGE_UNAVAILABLE", "Could not sign private download URL.")
        return self._abs_url(str(resp.json()["signedURL"]))

    async def download_bytes(self, bucket: str, path: str, *, max_bytes: int) -> bytes:
        encoded_path = quote(path, safe="/")
        url = f"{self._base}/storage/v1/object/authenticated/{bucket}/{encoded_path}"
        async with httpx.AsyncClient(timeout=self._timeout) as client:
            resp = await client.get(url, headers=self._headers())
        if resp.status_code >= 400:
            raise AppError(502, "STORAGE_UNAVAILABLE", "Could not load stored upload.")
        if len(resp.content) > max_bytes:
            raise AppError(413, "PAYLOAD_TOO_LARGE", "Stored file exceeds size limit.")
        return resp.content

    async def delete_objects(self, bucket: str, paths: list[str]) -> None:
        if not paths:
            return
        url = f"{self._base}/storage/v1/object/{bucket}"
        async with httpx.AsyncClient(timeout=self._timeout) as client:
            await client.request("DELETE", url, headers=self._headers(), json={"prefixes": paths})


def get_storage_client() -> PrivateStorageClient:
    s = get_settings()
    return SupabaseStorageClient(supabase_url=s.supabase_url, service_role_key=s.supabase_service_role_key)
