"""Phase 13 timetable upload security, signed URLs, Gemini extraction worker, dedupe & confirm tests.

Opt in: KAIRON_TEST_ENV=real
"""

import hashlib
import json
import struct
from datetime import UTC, datetime, timedelta

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient

from app.modules.ai.providers.base import ProviderError, StructuredResult, TranscriptResult
from app.modules.ai.providers.router import ModelRouter, get_model_router
from app.modules.files.storage import get_storage_client
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


def _png_bytes(tag: bytes = b"A") -> bytes:
    ihdr = struct.pack(">IIBBBBB", 120, 80, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + ihdr + tag


class _MemoryStorage:
    def __init__(self) -> None:
        self.objects: dict[str, bytes] = {}
        self.upload_calls = 0

    async def create_signed_upload_url(self, bucket: str, path: str) -> tuple[str, str | None]:
        return f"https://storage.local/{bucket}/{path}?sig=exp60", "tok-1"

    async def upload_with_signed_url(self, signed_url: str, data: bytes, *, mime: str) -> None:
        self.upload_calls += 1
        key = signed_url.split("/user-uploads/")[1].split("?")[0]
        self.objects[key] = data

    async def create_signed_download_url(self, bucket: str, path: str, *, expires_in: int) -> str:
        return f"https://storage.local/{bucket}/{path}?exp={expires_in}"

    async def download_bytes(self, bucket: str, path: str, *, max_bytes: int) -> bytes:
        return self.objects[path]


class _StubVision:
    name = "gemini"

    def __init__(self, payload: str, *, fail: bool = False) -> None:
        self.payload = payload
        self.fail = fail
        self.calls = 0

    async def transcribe(
        self, audio: bytes, *, mime_type: str, filename: str, language: str | None = None
    ) -> TranscriptResult:
        raise NotImplementedError

    async def generate_structured(
        self, *, system_prompt: str, user_data: str, model: str, max_tokens: int = 800
    ) -> StructuredResult:
        raise NotImplementedError

    async def analyze_document(
        self, *, data: bytes, mime_type: str, system_prompt: str, user_prompt: str, model: str, max_tokens: int = 1600
    ) -> StructuredResult:
        self.calls += 1
        if self.fail:
            raise ProviderError("AI_PROVIDER_UNAVAILABLE", "Vision model busy.", status_code=503)
        return StructuredResult(raw_text=self.payload, provider="gemini", model=model)


async def test_timetable_import_security_dedupe_conflicts_and_confirm(
    api: AsyncClient, users: tuple[TestUser, TestUser]
) -> None:
    a, b = users
    storage = _MemoryStorage()
    assert isinstance(api._transport, ASGITransport)
    target_app = api._transport.app
    assert isinstance(target_app, FastAPI)
    target_app.dependency_overrides[get_storage_client] = lambda: storage

    # Add an existing fixed commitment on Monday 09:00-10:00 UTC to verify conflict detection.
    await api.patch("/api/v1/profile", headers=a.headers, json={"timezone": "UTC"})
    now_utc = datetime.now(UTC)
    days_to_mon = (0 - now_utc.weekday()) % 7
    mon = (now_utc + timedelta(days=days_to_mon)).date()
    mon_9 = datetime(mon.year, mon.month, mon.day, 9, 0, tzinfo=UTC)
    existing_ev = await api.post(
        "/api/v1/calendar/events",
        headers=a.headers,
        json={
            "title": "Existing Morning Standup",
            "start_at": mon_9.isoformat(),
            "end_at": (mon_9 + timedelta(hours=1)).isoformat(),
            "timezone": "UTC",
            "recurrence_weekdays": [1],
            "is_fixed": True,
        },
    )
    assert existing_ev.status_code == 201, existing_ev.text

    vision = _StubVision(
        json.dumps(
            {
                "events": [
                    {
                        "title": "Operating Systems",
                        "weekday": 1,
                        "start_time": "09:30",
                        "end_time": "11:00",
                        "location": "Room 301",
                    },
                    {
                        "title": "Algorithms Lab",
                        "weekday": 3,
                        "start_time": "14:00",
                        "end_time": "16:00",
                        "location": "Lab B",
                    },
                ]
            }
        )
    )
    router = ModelRouter(
        stt_provider=None,
        primary_llm=None,
        fallback_llm=vision,
        fast_model="none",
        fallback_model="gemini-vision-test",
    )
    target_app.dependency_overrides[get_model_router] = lambda: router

    try:
        # 1. Path traversal & content-type spoofing rejected cleanly.
        assert (
            await api.post(
                "/api/v1/timetable/import",
                headers=a.headers,
                files={"file": ("../../etc/passwd.png", _png_bytes(), "image/png")},
            )
        ).status_code == 422
        assert (
            await api.post(
                "/api/v1/timetable/import",
                headers=a.headers,
                files={"file": ("fake.pdf", b"<html>bad</html>", "application/pdf")},
            )
        ).status_code == 422

        # 2. Signed URL + import-file flow OR multipart upload -> 202 processing, private storage key.
        png1 = _png_bytes(b"TT1")
        sha1 = hashlib.sha256(png1).hexdigest()
        up_req = await api.post(
            "/api/v1/files/upload-url",
            headers=a.headers,
            json={"filename": "semester.png", "mime": "image/png", "size": len(png1), "sha256": sha1},
        )
        assert up_req.status_code == 200, up_req.text
        up_json = up_req.json()
        assert up_json["expires_in"] == 60
        assert up_json["storage_path"].startswith(f"{a.id}/") and "semester" not in up_json["storage_path"]
        await storage.upload_with_signed_url(up_json["upload_url"], png1, mime="image/png")

        imp_start = await api.post(
            "/api/v1/timetable/import-file", headers=a.headers, json={"file_id": up_json["file_id"]}
        )
        assert imp_start.status_code == 202, imp_start.text
        imp_id = imp_start.json()["import_id"]

        # Unauthorized cross-user access to file signed URL or timetable import -> 404.
        assert (await api.get(f"/api/v1/files/{up_json['file_id']}/signed-url", headers=b.headers)).status_code == 404
        assert (await api.get(f"/api/v1/timetable/imports/{imp_id}", headers=b.headers)).status_code == 404
        assert (await api.get(f"/api/v1/files/{up_json['file_id']}/signed-url", headers=a.headers)).status_code == 200

        # Background extraction task already ran via BackgroundTasks!
        assert vision.calls == 1

        reviewed = (await api.get(f"/api/v1/timetable/imports/{imp_id}", headers=a.headers)).json()
        assert reviewed["status"] == "review_required"
        events = reviewed["events"]
        assert len(events) == 2
        os_ev = next(e for e in events if e["title"] == "Operating Systems")
        algo_ev = next(e for e in events if e["title"] == "Algorithms Lab")
        assert os_ev["status"] == "conflict" and "Existing Morning Standup" in os_ev["conflicts"][0]
        assert algo_ev["status"] == "ok" and algo_ev["conflicts"] == []

        # 3. Duplicate upload with identical file bytes returns existing import without calling Gemini again!
        dup = await api.post(
            "/api/v1/timetable/import",
            headers=a.headers,
            files={"file": ("copy.png", png1, "image/png")},
        )
        assert dup.status_code == 200 and dup.json()["deduplicated"] is True and dup.json()["import_id"] == imp_id
        assert vision.calls == 1

        # 4. Confirm non-conflicting class only -> creates fixed calendar_event with source='import'.
        conf = await api.post(
            f"/api/v1/timetable/imports/{imp_id}/confirm",
            headers=a.headers,
            json={"event_ids": [algo_ev["id"]]},
        )
        assert conf.status_code == 200, conf.text
        conf_json = conf.json()
        assert conf_json["status"] == "confirmed" and conf_json["created_count"] == 1
        assert conf_json["events"][0]["source"] == "import" and conf_json["events"][0]["is_fixed"] is True

        # 5. Failure handling when vision fails + reject flow.
        png2 = _png_bytes(b"TT2")
        fail_router = ModelRouter(
            stt_provider=None,
            primary_llm=None,
            fallback_llm=_StubVision("{}", fail=True),
            fast_model="none",
            fallback_model="gemini-vision-test",
        )
        target_app.dependency_overrides[get_model_router] = lambda: fail_router
        imp2 = await api.post(
            "/api/v1/timetable/import",
            headers=a.headers,
            files={"file": ("fall.png", png2, "image/png")},
        )
        assert imp2.status_code == 202
        failed_imp = (await api.get(f"/api/v1/timetable/imports/{imp2.json()['import_id']}", headers=a.headers)).json()
        assert failed_imp["status"] == "failed" and failed_imp["errors"]

        target_app.dependency_overrides[get_model_router] = lambda: router
        png3 = _png_bytes(b"TT3")
        imp3 = await api.post(
            "/api/v1/timetable/import",
            headers=a.headers,
            files={"file": ("rej.png", png3, "image/png")},
        )
        assert imp3.status_code == 202
        rej = await api.post(f"/api/v1/timetable/imports/{imp3.json()['import_id']}/reject", headers=a.headers)
        assert rej.status_code == 200 and rej.json()["status"] == "rejected"
    finally:
        target_app.dependency_overrides.pop(get_storage_client, None)
        target_app.dependency_overrides.pop(get_model_router, None)

    # RLS check on files and timetable_imports.
    conn = await db_connect()
    try:
        async with conn.transaction():
            await conn.execute("set local role authenticated")
            await conn.execute("select set_config('request.jwt.claims', $1, true)", json.dumps({"sub": str(b.id)}))
            assert await conn.fetchval("select count(*) from public.files where user_id = $1", a.id) == 0
            assert await conn.fetchval("select count(*) from public.timetable_imports where user_id = $1", a.id) == 0
    finally:
        await conn.close()


async def test_new_timetable_replaces_the_old_one_and_keeps_routines(
    api: AsyncClient, users: tuple[TestUser, TestUser]
) -> None:
    """Re-uploading a timetable from "Update my plan": old imported classes go, manual routines stay."""
    a, _ = users
    storage = _MemoryStorage()
    assert isinstance(api._transport, ASGITransport)
    target_app = api._transport.app
    assert isinstance(target_app, FastAPI)
    target_app.dependency_overrides[get_storage_client] = lambda: storage
    await api.patch("/api/v1/profile", headers=a.headers, json={"timezone": "UTC"})

    def router_for(events: list[dict[str, object]]) -> ModelRouter:
        return ModelRouter(
            stt_provider=None,
            primary_llm=None,
            fallback_llm=_StubVision(json.dumps({"events": events})),
            fast_model="none",
            fallback_model="gemini-vision-test",
        )

    async def import_and_confirm(tag: bytes, events: list[dict[str, object]], *, replace: bool) -> dict[str, object]:
        target_app.dependency_overrides[get_model_router] = lambda: router_for(events)
        start = await api.post(
            "/api/v1/timetable/import",
            headers=a.headers,
            data={"replace": "true"} if replace else {},
            files={"file": ("week.png", _png_bytes(tag), "image/png")},
        )
        assert start.status_code == 202, start.text
        imp_id = start.json()["import_id"]
        reviewed = (await api.get(f"/api/v1/timetable/imports/{imp_id}", headers=a.headers)).json()
        assert reviewed["status"] == "review_required", reviewed
        body: dict[str, object] = {"event_ids": [e["id"] for e in reviewed["events"] if e["status"] == "ok"]}
        if replace:
            body["replace_previous"] = True
        conf = await api.post(f"/api/v1/timetable/imports/{imp_id}/confirm", headers=a.headers, json=body)
        return {"review": reviewed, "confirm": conf}

    old_week = [
        {"title": "Old Physics", "weekday": 2, "start_time": "09:00", "end_time": "10:30"},
        {"title": "Old Chemistry", "weekday": 5, "start_time": "11:00", "end_time": "12:00"},
    ]
    new_week = [
        {"title": "New Physics", "weekday": 2, "start_time": "09:30", "end_time": "11:00"},  # overlaps Old Physics
        {"title": "New Maths", "weekday": 4, "start_time": "14:00", "end_time": "15:00"},
    ]
    try:
        first = await import_and_confirm(b"OLD", old_week, replace=False)
        assert first["confirm"].status_code == 200, first["confirm"].text  # type: ignore[attr-defined]

        now = datetime.now(UTC)
        dinner = datetime(now.year, now.month, now.day, 20, 0, tzinfo=UTC) + timedelta(days=1)
        routine = await api.post(
            "/api/v1/calendar/events",
            headers=a.headers,
            json={
                "title": "Dinner",
                "start_at": dinner.isoformat(),
                "end_at": (dinner + timedelta(minutes=30)).isoformat(),
                "timezone": "UTC",
                "recurrence_weekdays": [1, 2, 3, 4, 5, 6, 7],
                "is_fixed": True,
            },
        )
        assert routine.status_code == 201, routine.text

        # Without replace, the overlapping class is flagged and left out (onboarding behaviour, unchanged).
        kept = await import_and_confirm(b"NEW-KEEP", new_week, replace=False)
        flagged = {e["title"]: e["status"] for e in kept["review"]["events"]}  # type: ignore[index]
        assert flagged == {"New Physics": "conflict", "New Maths": "ok"}

        # With replace, nothing is flagged against the old timetable, and confirming swaps it out.
        swapped = await import_and_confirm(b"NEW-REPLACE", new_week, replace=True)
        assert {e["status"] for e in swapped["review"]["events"]} == {"ok"}, swapped["review"]  # type: ignore[index]
        assert swapped["confirm"].status_code == 200, swapped["confirm"].text  # type: ignore[attr-defined]
        assert swapped["confirm"].json()["created_count"] == 2  # type: ignore[attr-defined]

        listed = await api.get("/api/v1/calendar/events", headers=a.headers, params={"fixed": True, "limit": 100})
        titles = {e["title"] for e in listed.json()["items"]}
        assert {"Dinner", "New Maths", "New Physics"} <= titles  # the routine survives the swap
        assert not titles & {"Old Physics", "Old Chemistry", "Algorithms Lab"}  # every earlier imported class is gone

        # Imported classes can now be edited in the app (they used to be locked like Google Calendar events).
        maths = next(e for e in listed.json()["items"] if e["title"] == "New Maths")
        moved = await api.patch(
            f"/api/v1/calendar/events/{maths['id']}", headers=a.headers, json={"title": "New Maths (Room 2)"}
        )
        assert moved.status_code == 200, moved.text
        routine_id = routine.json()["id"]
        dinner_moved = await api.patch(
            f"/api/v1/calendar/events/{routine_id}",
            headers=a.headers,
            json={
                "start_at": (dinner + timedelta(hours=1)).isoformat(),
                "end_at": (dinner + timedelta(hours=1, minutes=30)).isoformat(),
            },
        )
        assert dinner_moved.status_code == 200, dinner_moved.text
    finally:
        target_app.dependency_overrides.pop(get_storage_client, None)
        target_app.dependency_overrides.pop(get_model_router, None)
