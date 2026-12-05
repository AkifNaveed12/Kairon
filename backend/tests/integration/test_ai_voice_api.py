"""Phase 12 voice transcription, structured parse, proposals, safety & RLS tests.

Opt in: KAIRON_TEST_ENV=real
"""

import json
from datetime import UTC, datetime, timedelta
from uuid import UUID

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient
from sqlalchemy import update

from app.core.config import get_settings
from app.core.database import get_sessionmaker
from app.modules.ai.models import AIProposal
from app.modules.ai.providers.base import ProviderError, StructuredResult, TranscriptResult
from app.modules.ai.providers.router import ModelRouter, get_model_router
from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser, db_connect

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")


class _StubSTT:
    name = "groq"

    def __init__(self, text: str = "I want to study FastAPI for six weeks.", fail: bool = False) -> None:
        self.text = text
        self.fail = fail

    async def transcribe(
        self, audio: bytes, *, mime_type: str, filename: str, language: str | None = None
    ) -> TranscriptResult:
        if self.fail:
            raise ProviderError("AI_PROVIDER_TIMEOUT", "AI service timed out. Try again.", status_code=504)
        return TranscriptResult(
            text=self.text, provider="groq", model="whisper-test", language="en", duration_seconds=4.2
        )

    async def generate_structured(
        self, *, system_prompt: str, user_data: str, model: str, max_tokens: int = 800
    ) -> StructuredResult:
        raise NotImplementedError

    async def analyze_document(
        self, *, data: bytes, mime_type: str, system_prompt: str, user_prompt: str, model: str, max_tokens: int = 1600
    ) -> StructuredResult:
        raise NotImplementedError


class _StubLLM:
    name = "groq"

    def __init__(self, payload: str) -> None:
        self.payload = payload

    async def transcribe(
        self, audio: bytes, *, mime_type: str, filename: str, language: str | None = None
    ) -> TranscriptResult:
        raise NotImplementedError

    async def generate_structured(
        self, *, system_prompt: str, user_data: str, model: str, max_tokens: int = 800
    ) -> StructuredResult:
        return StructuredResult(raw_text=self.payload, provider="groq", model="llama-test")

    async def analyze_document(
        self, *, data: bytes, mime_type: str, system_prompt: str, user_prompt: str, model: str, max_tokens: int = 1600
    ) -> StructuredResult:
        raise NotImplementedError


async def test_voice_transcribe_parse_proposals_safety_and_budget(
    api: AsyncClient, users: tuple[TestUser, TestUser], monkeypatch: pytest.MonkeyPatch
) -> None:
    a, b = users

    llm_response = json.dumps(
        {
            "summary": "Create goal to learn FastAPI over 6 weeks",
            "confidence": 0.91,
            "needs_clarification": False,
            "clarification_question": None,
            "intent": {
                "type": "goal",
                "data": {
                    "title": "Learn FastAPI",
                    "description": "Practice FastAPI APIs and Postgres.",
                    "priority": "high",
                    "target_window_weeks": 6,
                },
            },
        }
    )
    stub_router = ModelRouter(
        stt_provider=_StubSTT(),
        primary_llm=_StubLLM(llm_response),
        fallback_llm=None,
        fast_model="llama-test",
        fallback_model="gemini-test",
    )
    assert isinstance(api._transport, ASGITransport)
    target_app = api._transport.app
    assert isinstance(target_app, FastAPI)
    target_app.dependency_overrides[get_model_router] = lambda: stub_router
    try:
        # 1. Invalid MIME / spoofed file / too long duration / empty audio rejected cleanly.
        assert (
            await api.post(
                "/api/v1/ai/voice/transcribe",
                headers=a.headers,
                files={"file": ("bad.txt", b"hello", "text/plain")},
            )
        ).status_code == 415
        assert (
            await api.post(
                "/api/v1/ai/voice/transcribe",
                headers=a.headers,
                files={"file": ("spoof.wav", b"<html>nope</html>", "audio/wav")},
            )
        ).status_code == 422
        assert (
            await api.post(
                "/api/v1/ai/voice/transcribe",
                headers=a.headers,
                files={"file": ("long.wav", b"RIFF0000", "audio/wav")},
                data={"duration_seconds": "999"},
            )
        ).status_code == 422

        # 2. Valid audio transcribes cleanly without storing audio or transcript text in ai_interactions.
        tr = await api.post(
            "/api/v1/ai/voice/transcribe",
            headers=a.headers,
            files={"file": ("draft.m4a", b"ftypM4A0000", "audio/m4a")},
            data={"duration_seconds": "4.2"},
        )
        assert tr.status_code == 200, tr.text
        transcript = tr.json()["transcript"]
        assert "FastAPI" in transcript

        # 3. Parse creates a pending proposal ONLY (zero goals persisted before confirmation!).
        goals_before = (await api.get("/api/v1/goals", headers=a.headers)).json()["items"]
        parsed = await api.post(
            "/api/v1/ai/voice/parse",
            headers=a.headers,
            json={"transcript": transcript, "context_hint": "goal"},
        )
        assert parsed.status_code == 200, parsed.text
        p_json = parsed.json()
        assert p_json["status"] == "pending_confirmation"
        proposal_id = p_json["proposal_id"]
        assert (await api.get("/api/v1/goals", headers=a.headers)).json()["items"] == goals_before

        # Cross-user IDOR on proposal -> 404.
        assert (await api.get(f"/api/v1/ai/proposals/{proposal_id}", headers=b.headers)).status_code == 404
        assert (
            await api.post(f"/api/v1/ai/proposals/{proposal_id}/confirm", headers=b.headers, json={})
        ).status_code == 404

        # Confirm persists goal through owning Goals service & marks proposal applied.
        conf = await api.post(
            f"/api/v1/ai/proposals/{proposal_id}/confirm",
            headers=a.headers,
            json={"title": "Learn FastAPI & Postgres"},
        )
        assert conf.status_code == 200, conf.text
        assert conf.json()["status"] == "applied" and conf.json()["entity_type"] == "goal"
        goals_after = (await api.get("/api/v1/goals", headers=a.headers)).json()["items"]
        assert any(g["title"] == "Learn FastAPI & Postgres" for g in goals_after)

        # Double confirmation rejects transition cleanly (409).
        assert (
            await api.post(f"/api/v1/ai/proposals/{proposal_id}/confirm", headers=a.headers, json={})
        ).status_code == 409

        # 4. Ambiguous availability flags needs_clarification=True and rejects incomplete confirm!
        ambig_router = ModelRouter(
            stt_provider=_StubSTT("Study every evening"),
            primary_llm=_StubLLM(
                json.dumps(
                    {
                        "summary": "Add evening study hours",
                        "confidence": 0.78,
                        "needs_clarification": False,
                        "intent": {"type": "availability", "data": {"title": "Evening study", "weekdays": [1, 3]}},
                    }
                )
            ),
            fallback_llm=None,
            fast_model="llama-test",
            fallback_model="gemini-test",
        )
        target_app.dependency_overrides[get_model_router] = lambda: ambig_router
        ambig = (
            await api.post("/api/v1/ai/voice/parse", headers=a.headers, json={"transcript": "Study every evening"})
        ).json()
        assert ambig["needs_clarification"] is True
        ambig_id = ambig["proposal_id"]
        assert (
            await api.post(f"/api/v1/ai/proposals/{ambig_id}/confirm", headers=a.headers, json={})
        ).status_code == 422

        # Reject second proposal cleanly.
        assert (await api.post(f"/api/v1/ai/proposals/{ambig_id}/reject", headers=a.headers)).json()[
            "status"
        ] == "rejected"

        # Expired proposal rejects confirm with 409 PROPOSAL_EXPIRED.
        p3 = (await api.post("/api/v1/ai/voice/parse", headers=a.headers, json={"transcript": "Study later"})).json()
        async with get_sessionmaker().begin() as db:
            await db.execute(
                update(AIProposal)
                .where(AIProposal.id == UUID(p3["proposal_id"]))
                .values(expires_at=datetime.now(UTC) - timedelta(hours=1))
            )
        exp_res = await api.post(f"/api/v1/ai/proposals/{p3['proposal_id']}/confirm", headers=a.headers, json={})
        assert exp_res.status_code == 409 and exp_res.json()["error"]["code"] == "PROPOSAL_EXPIRED"

        # 5. Daily budget enforcement -> 429 AI_BUDGET_EXCEEDED.
        monkeypatch.setattr(get_settings(), "ai_daily_requests_per_user", 1)
        budget_res = await api.post("/api/v1/ai/voice/parse", headers=a.headers, json={"transcript": "Add a task"})
        assert budget_res.status_code == 429 and budget_res.json()["error"]["code"] == "AI_BUDGET_EXCEEDED"
    finally:
        target_app.dependency_overrides.pop(get_model_router, None)

    # Verify RLS & privacy minimization on ai_interactions / ai_proposals.
    conn = await db_connect()
    try:
        rows = await conn.fetch(
            "select input_metadata, output_data from public.ai_interactions where user_id = $1", a.id
        )
        assert rows
        assert all(
            "FastAPI" not in str(r["input_metadata"]) and "Study every evening" not in str(r["input_metadata"])
            for r in rows
        )

        async with conn.transaction():
            await conn.execute("set local role authenticated")
            await conn.execute("select set_config('request.jwt.claims', $1, true)", json.dumps({"sub": str(b.id)}))
            assert await conn.fetchval("select count(*) from public.ai_interactions where user_id = $1", a.id) == 0
            assert await conn.fetchval("select count(*) from public.ai_proposals where user_id = $1", a.id) == 0
    finally:
        await conn.close()
