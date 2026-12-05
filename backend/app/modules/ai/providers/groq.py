from typing import Any

import httpx

from app.modules.ai.providers.base import ProviderError, StructuredResult, TranscriptResult, send_with_retries


class GroqProvider:
    """Groq adapter for Whisper STT and fast structured JSON extraction."""

    name = "groq"
    base_url = "https://api.groq.com/openai/v1"

    def __init__(
        self,
        *,
        api_key: str,
        stt_model: str,
        timeout_seconds: float = 20.0,
        max_retries: int = 2,
        client: httpx.AsyncClient | None = None,
    ) -> None:
        self._api_key = api_key
        self._stt_model = stt_model
        self._timeout = timeout_seconds
        self._max_retries = max_retries
        self._client = client

    async def _send(self, method: str, path: str, **kwargs: Any) -> httpx.Response:
        if not self._api_key:
            raise ProviderError("AI_PROVIDER_UNAVAILABLE", "Voice provider is not configured.", status_code=503)
        headers = {"Authorization": f"Bearer {self._api_key}"}
        return await send_with_retries(
            lambda c: c.request(method, f"{self.base_url}{path}", headers=headers, **kwargs),
            timeout_seconds=self._timeout,
            max_retries=self._max_retries,
            client=self._client,
        )

    async def transcribe(
        self, audio: bytes, *, mime_type: str, filename: str, language: str | None = None
    ) -> TranscriptResult:
        data: dict[str, Any] = {"model": self._stt_model, "response_format": "verbose_json"}
        if language:
            data["language"] = language
        resp = await self._send(
            "POST",
            "/audio/transcriptions",
            files={"file": (filename, audio, mime_type)},
            data=data,
        )
        body = resp.json()
        return TranscriptResult(
            text=str(body.get("text", "")),
            provider=self.name,
            model=self._stt_model,
            language=body.get("language"),
            duration_seconds=body.get("duration"),
        )

    async def generate_structured(
        self, *, system_prompt: str, user_data: str, model: str, max_tokens: int = 800
    ) -> StructuredResult:
        resp = await self._send(
            "POST",
            "/chat/completions",
            json={
                "model": model,
                "temperature": 0.1,
                "max_tokens": max_tokens,
                "response_format": {"type": "json_object"},
                "messages": [
                    {"role": "system", "content": system_prompt},
                    {"role": "user", "content": user_data},
                ],
            },
        )
        body = resp.json()
        content = body["choices"][0]["message"]["content"]
        return StructuredResult(raw_text=str(content), provider=self.name, model=model)

    async def analyze_document(
        self, *, data: bytes, mime_type: str, system_prompt: str, user_prompt: str, model: str, max_tokens: int = 1600
    ) -> StructuredResult:
        raise ProviderError(
            "AI_PROVIDER_UNAVAILABLE", "Document extraction requires the vision provider.", status_code=503
        )
