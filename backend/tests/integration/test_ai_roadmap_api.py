"""Phase 14 AI roadmap extraction, syllabus file vision, planning assistant & RLS tests.

Opt in: KAIRON_TEST_ENV=real
"""

import json
import struct
import zlib
from typing import Any
from uuid import UUID

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient

from app.core.config import get_settings
from app.modules.ai.providers.base import StructuredResult, TranscriptResult
from app.modules.ai.providers.router import ModelRouter, get_model_router
from app.modules.files.storage import PrivateStorageClient, get_storage_client
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


def _png_bytes(width: int = 16, height: int = 16) -> bytes:
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    raw = b"\x00" + b"\xff\xff\xff" * width * height
    compressed = zlib.compress(raw)

    def _chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    return b"\x89PNG\r\n\x1a\n" + _chunk(b"IHDR", ihdr) + _chunk(b"IDAT", compressed) + _chunk(b"IEND", b"")


class _StubRoadmapAI:
    name = "gemini"

    def __init__(self, responses: dict[str, str]) -> None:
        self.responses = responses

    async def transcribe(
        self, audio: bytes, *, mime_type: str, filename: str, language: str | None = None
    ) -> TranscriptResult:
        raise NotImplementedError

    async def generate_structured(
        self, *, system_prompt: str, user_data: str, model: str, max_tokens: int = 800
    ) -> StructuredResult:
        key = "assistant" if "planning assistant" in system_prompt.lower() else "roadmap"
        return StructuredResult(raw_text=self.responses[key], provider="groq", model="llama-test")

    async def analyze_document(
        self, *, data: bytes, mime_type: str, system_prompt: str, user_prompt: str, model: str, max_tokens: int = 1600
    ) -> StructuredResult:
        return StructuredResult(raw_text=self.responses["roadmap"], provider="gemini", model="gemini-vision-test")


class _FakeStorage(PrivateStorageClient):
    def __init__(self) -> None:
        self.blobs: dict[str, bytes] = {}

    async def create_signed_upload_url(self, bucket: str, path: str) -> tuple[str, str | None]:
        return f"https://storage.example/upload/{bucket}/{path}", "tok-upload"

    async def upload_with_signed_url(self, signed_url: str, data: bytes, *, mime: str) -> None:
        self.blobs[signed_url] = data

    async def create_signed_download_url(self, bucket: str, path: str, *, expires_in: int) -> str:
        return f"https://storage.example/dl/{bucket}/{path}?exp={expires_in}"

    async def download_bytes(self, bucket: str, path: str, *, max_bytes: int) -> bytes:
        return self.blobs[path]


async def test_ai_roadmap_extract_assistant_dedupe_rls_and_budget(
    api: AsyncClient, users: tuple[TestUser, TestUser], monkeypatch: pytest.MonkeyPatch
) -> None:
    a, b = users

    roadmap_json = json.dumps(
        {
            "summary": "2-stage FastAPI study plan with resources",
            "confidence": 0.92,
            "needs_clarification": False,
            "clarification_question": None,
            "roadmap": {
                "title": "FastAPI Mastery",
                "description": "Foundations followed by SQLAlchemy async APIs",
                "items": [
                    {
                        "ref": "stage1",
                        "parent_ref": None,
                        "title": "Stage 1: Core API",
                        "description": "Routing and validation",
                        "estimated_minutes": 180,
                    },
                    {
                        "ref": "step1",
                        "parent_ref": "stage1",
                        "title": "Pydantic Models",
                        "estimated_minutes": 90,
                    },
                    {
                        "ref": "step2",
                        "parent_ref": "stage1",
                        "title": "Async Postgres",
                        "estimated_minutes": 120,
                        "depends_on": ["step1"],
                    },
                    # Extra unselected step to verify selective confirmation.
                    {
                        "ref": "step3",
                        "parent_ref": "stage1",
                        "title": "Optional Extras",
                        "estimated_minutes": 60,
                    },
                ],
                "resources": [
                    {"title": "FastAPI Official", "url": "https://fastapi.tiangolo.com/", "type": "docs"},
                    {"title": "Bad", "url": "javascript:alert(1)", "type": "website"},
                ],
            },
        }
    )
    assistant_json = json.dumps(
        {
            "answer": "I can run the deterministic scheduler to rebalance remaining study blocks this week.",
            "needs_clarification": False,
            "clarification_question": None,
            "action": {
                "type": "reschedule",
                "summary": "Rebalance upcoming study blocks around today's changes",
                "confidence": 0.88,
                "data": {"title": "Rebalance week"},
            },
        }
    )

    ai_stub = _StubRoadmapAI({"roadmap": roadmap_json, "assistant": assistant_json})
    router_stub = ModelRouter(
        stt_provider=None,
        primary_llm=ai_stub,
        fallback_llm=ai_stub,
        fast_model="llama-test",
        fallback_model="gemini-vision-test",
        vision_provider=ai_stub,
        vision_model="gemini-vision-test",
    )
    fake_storage = _FakeStorage()

    transport: ASGITransport = api._transport  # type: ignore[assignment]
    fastapi_app: FastAPI = transport.app  # type: ignore[assignment]
    fastapi_app.dependency_overrides[get_model_router] = lambda: router_stub
    fastapi_app.dependency_overrides[get_storage_client] = lambda: fake_storage

    try:
        # 1. Seed goal + existing duplicate resource URL + invalid URL validation check.
        g_res = await api.post("/api/v1/goals", json={"title": "Master FastAPI"}, headers=a.headers)
        assert g_res.status_code == 201
        goal_id = g_res.json()["id"]

        dup_res = await api.post(
            "/api/v1/resources",
            json={"title": "FastAPI Official", "url": "https://fastapi.tiangolo.com/", "type": "docs"},
            headers=a.headers,
        )
        assert dup_res.status_code == 201

        bad_extract = await api.post(
            "/api/v1/ai/extract-roadmap",
            json={"goal_id": goal_id, "source_url": "javascript:alert(1)"},
            headers=a.headers,
        )
        assert bad_extract.status_code == 422

        # 2. Extract roadmap via text & source_url -> queued job -> proposal.
        ext = await api.post(
            "/api/v1/ai/extract-roadmap",
            json={
                "goal_id": goal_id,
                "text": "Teach me FastAPI routing, Pydantic validation, and async Postgres",
                "source_url": "https://docs.python.org/3/",
            },
            headers=a.headers,
        )
        assert ext.status_code == 202
        job_id = ext.json()["job_id"]

        job = await api.get(f"/api/v1/jobs/{job_id}", headers=a.headers)
        assert job.status_code == 200
        assert job.json()["status"] == "succeeded", job.json()
        proposal_id = job.json()["result"]["proposal_id"]

        # Owner gets proposal; user B hits 404 (isolation).
        prop_a = await api.get(f"/api/v1/ai/proposals/{proposal_id}", headers=a.headers)
        assert prop_a.status_code == 200
        assert prop_a.json()["status"] == "pending_confirmation"
        prop_b = await api.get(f"/api/v1/ai/proposals/{proposal_id}", headers=b.headers)
        assert prop_b.status_code == 404

        # 3. Confirm selectively with Idempotency-Key -> creates Roadmap, 3 items, prereq & deduplicated resources.
        confirm_body: dict[str, Any] = {
            "title": "FastAPI Mastery Revised",
            "selected_refs": ["stage1", "step1", "step2"],
        }
        c1 = await api.post(
            f"/api/v1/ai/proposals/{proposal_id}/confirm",
            json=confirm_body,
            headers={**a.headers, "Idempotency-Key": "roadmap-confirm-1"},
        )
        assert c1.status_code == 200, c1.text
        c2 = await api.post(
            f"/api/v1/ai/proposals/{proposal_id}/confirm",
            json=confirm_body,
            headers={**a.headers, "Idempotency-Key": "roadmap-confirm-1"},
        )
        assert c2.status_code == 200
        assert c1.json() == c2.json()
        roadmap_id = c1.json()["entity_id"]
        assert c1.json()["applied"]["created_items"] == 3

        items = (await api.get(f"/api/v1/roadmaps/{roadmap_id}/items", headers=a.headers)).json()
        assert len(items) == 3
        step2 = next(i for i in items if i["title"] == "Async Postgres")
        step1 = next(i for i in items if i["title"] == "Pydantic Models")
        assert step2["prerequisite_ids"] == [step1["id"]]

        # Existing FastAPI Docs URL reused instead of duplicated; docs.python.org created -> 2 total resources.
        resources_list = (await api.get("/api/v1/resources", headers=a.headers)).json()["items"]
        assert len(resources_list) == 2

        # 4. File-backed extraction reuses Phase 13 private storage.
        import hashlib

        png = _png_bytes()
        sha = hashlib.sha256(png).hexdigest()
        up_direct = await api.post(
            "/api/v1/files",
            files={"file": ("syllabus.png", png, "image/png")},
            headers=a.headers,
        )
        assert up_direct.status_code == 201
        fake_storage.blobs[
            # upload_with_signed_url in _FakeStorage stores by signed_url key; store by path too.
            next(iter(fake_storage.blobs))
        ] = png

        up = await api.post(
            "/api/v1/files/upload-url",
            json={"filename": "syllabus.png", "mime": "image/png", "size": len(png), "sha256": sha},
            headers=a.headers,
        )
        assert up.status_code == 200
        file_id = up.json()["file_id"]
        fake_storage.blobs[up.json()["storage_path"]] = png

        ext_file = await api.post(
            "/api/v1/ai/extract-roadmap",
            json={"goal_id": goal_id, "file_id": file_id},
            headers=a.headers,
        )
        assert ext_file.status_code == 202
        job2 = (await api.get(f"/api/v1/jobs/{ext_file.json()['job_id']}", headers=a.headers)).json()
        assert job2["status"] == "succeeded"
        rej = await api.post(f"/api/v1/ai/proposals/{job2['result']['proposal_id']}/reject", headers=a.headers)
        assert rej.status_code == 200
        assert rej.json()["status"] == "rejected"

        # 5. Assistant endpoint proposes reschedule without mutating schedule blocks before confirmation.
        asst = await api.post(
            "/api/v1/ai/assistant",
            json={"message": "I missed two blocks, can you rebalance my schedule?"},
            headers=a.headers,
        )
        assert asst.status_code == 200, asst.text
        asst_data = asst.json()
        assert asst_data["action"]["type"] == "reschedule"
        res_prop_id = asst_data["proposal_id"]

        conf_resched = await api.post(
            f"/api/v1/ai/proposals/{res_prop_id}/confirm",
            json={},
            headers={**a.headers, "Idempotency-Key": "asst-resched-1"},
        )
        assert conf_resched.status_code == 200, conf_resched.text
        assert conf_resched.json()["entity_type"] == "reschedule"

        # 6. Budget enforcement (cap = 3 succeeded calls today -> 429 on 4th).
        monkeypatch.setattr(get_settings(), "ai_daily_requests_per_user", 3)
        over_budget = await api.post(
            "/api/v1/ai/assistant",
            json={"message": "Another suggestion please"},
            headers=a.headers,
        )
        assert over_budget.status_code == 429
        assert over_budget.json()["error"]["code"] == "AI_BUDGET_EXCEEDED"

        # 7. DB RLS check: user B sees zero rows created by user A in ai_proposals.
        conn = await db_connect()
        try:
            async with conn.transaction():
                await conn.execute("select set_config('request.jwt.claim.sub', $1, true)", str(b.id))
                await conn.execute("set local role authenticated")
                visible = await conn.fetchval(
                    "select count(*) from public.ai_proposals where id = $1", UUID(proposal_id)
                )
                assert visible == 0
        finally:
            await conn.close()
    finally:
        fastapi_app.dependency_overrides.clear()
