"""Profile photo: upload, replace (old object deleted), isolation, remove. Opt in: KAIRON_TEST_ENV=real"""

import struct

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient

from app.modules.files.storage import get_storage_client
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


def _png(tag: bytes) -> bytes:
    return b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + struct.pack(">IIBBBBB", 64, 64, 8, 2, 0, 0, 0) + tag


class _MemoryStorage:
    def __init__(self) -> None:
        self.objects: dict[str, bytes] = {}

    async def create_signed_upload_url(self, bucket: str, path: str) -> tuple[str, str | None]:
        return f"https://storage.local/{bucket}/{path}?sig=1", None

    async def upload_with_signed_url(self, signed_url: str, data: bytes, *, mime: str) -> None:
        self.objects[signed_url.split("/user-uploads/")[1].split("?")[0]] = data

    async def create_signed_download_url(self, bucket: str, path: str, *, expires_in: int) -> str:
        return f"https://storage.local/{bucket}/{path}?exp={expires_in}"

    async def delete_objects(self, bucket: str, paths: list[str]) -> None:
        for p in paths:
            self.objects.pop(p, None)


async def test_avatar_upload_replace_isolation_and_remove(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, b = users
    storage = _MemoryStorage()
    assert isinstance(api._transport, ASGITransport)
    app = api._transport.app
    assert isinstance(app, FastAPI)
    app.dependency_overrides[get_storage_client] = lambda: storage
    try:
        # Not an image → rejected; a PDF is a valid upload elsewhere but not a photo.
        bad = await api.put(
            "/api/v1/profile/avatar", headers=a.headers, files={"file": ("doc.pdf", b"%PDF-1.4 x", "application/pdf")}
        )
        assert bad.status_code == 415

        first = await api.put(
            "/api/v1/profile/avatar", headers=a.headers, files={"file": ("me.png", _png(b"1"), "image/png")}
        )
        assert first.status_code == 200, first.text
        assert first.json()["url"].startswith("https://storage.local/user-uploads/") and len(storage.objects) == 1
        first_key = next(iter(storage.objects))
        assert first_key.startswith(f"{a.id}/")

        second = await api.put(
            "/api/v1/profile/avatar", headers=a.headers, files={"file": ("me2.png", _png(b"2"), "image/png")}
        )
        assert second.status_code == 200
        assert first_key not in storage.objects and len(storage.objects) == 1  # replaced, old object deleted

        # User B never sees A's photo.
        assert (await api.get("/api/v1/profile/avatar", headers=b.headers)).json()["url"] in (None, "")
        assert (await api.get("/api/v1/profile/avatar", headers=a.headers)).json()["url"] == second.json()["url"]

        assert (await api.delete("/api/v1/profile/avatar", headers=a.headers)).status_code == 204
        assert storage.objects == {}
        assert (await api.get("/api/v1/profile/avatar", headers=a.headers)).json()["url"] is None
    finally:
        app.dependency_overrides.pop(get_storage_client, None)
