import base64
from typing import Any

import httpx

from app.modules.ai.providers.base import ProviderError, StructuredResult, TranscriptResult, send_with_retries

# Gemini 3 "thinking" tokens count against maxOutputTokens; a small cap cuts the JSON answer off mid-string.
_MIN_OUTPUT_TOKENS = 8192


def _generation_config(model: str, max_tokens: int) -> dict[str, Any]:
    """JSON output config. Gemini 3 models default to high thinking (a timetable photo took ~115 s on Render);
    extraction is transcription-like, so "low" keeps accuracy at a fraction of the latency. Older models reject
    thinkingLevel, so it is only sent to gemini-3.x."""
    cfg: dict[str, Any] = {
        "temperature": 0.1,
        "maxOutputTokens": max(max_tokens, _MIN_OUTPUT_TOKENS),
        "responseMimeType": "application/json",
    }
    if model.startswith("gemini-3"):
        cfg["thinkingConfig"] = {"thinkingLevel": "low"}
    return cfg


class GeminiProvider:
    """Google Gemini adapter for fallback structured extraction and future multimodal import."""

    name = "gemini"
    base_url = "https://generativelanguage.googleapis.com/v1beta/models"

    def __init__(
        self,
        *,
        api_key: str,
        timeout_seconds: float = 20.0,
        max_retries: int = 2,
        client: httpx.AsyncClient | None = None,
        retry_timeouts: bool = True,
    ) -> None:
        self._api_key = api_key
        self._timeout = timeout_seconds
        self._max_retries = max_retries
        self._client = client
        self._retry_timeouts = retry_timeouts

    async def transcribe(
        self, audio: bytes, *, mime_type: str, filename: str, language: str | None = None
    ) -> TranscriptResult:
        raise ProviderError(
            "AI_PROVIDER_UNAVAILABLE", "Speech-to-text requires the primary audio provider.", status_code=503
        )

    async def generate_structured(
        self, *, system_prompt: str, user_data: str, model: str, max_tokens: int = 800
    ) -> StructuredResult:
        if not self._api_key:
            raise ProviderError("AI_PROVIDER_UNAVAILABLE", "AI provider is not configured.", status_code=503)

        url = f"{self.base_url}/{model}:generateContent"
        headers = {"x-goog-api-key": self._api_key}
        payload: dict[str, Any] = {
            "systemInstruction": {"parts": [{"text": system_prompt}]},
            "contents": [{"role": "user", "parts": [{"text": user_data}]}],
            "generationConfig": _generation_config(model, max_tokens),
        }
        resp = await send_with_retries(
            lambda c: c.post(url, headers=headers, json=payload),
            timeout_seconds=self._timeout,
            max_retries=self._max_retries,
            client=self._client,
        )
        try:
            text = resp.json()["candidates"][0]["content"]["parts"][0]["text"]
            return StructuredResult(raw_text=str(text), provider=self.name, model=model)
        except (ValueError, KeyError, IndexError) as exc:
            raise ProviderError(
                "AI_PROVIDER_UNAVAILABLE", "AI fallback returned malformed payload.", status_code=502
            ) from exc

    async def analyze_document(
        self, *, data: bytes, mime_type: str, system_prompt: str, user_prompt: str, model: str, max_tokens: int = 1600
    ) -> StructuredResult:
        if not self._api_key:
            raise ProviderError("AI_PROVIDER_UNAVAILABLE", "Vision AI provider is not configured.", status_code=503)

        url = f"{self.base_url}/{model}:generateContent"
        headers = {"x-goog-api-key": self._api_key}
        encoded = base64.b64encode(data).decode("ascii")
        payload: dict[str, Any] = {
            "systemInstruction": {"parts": [{"text": system_prompt}]},
            "contents": [
                {
                    "role": "user",
                    "parts": [
                        {"text": user_prompt},
                        {"inlineData": {"mimeType": mime_type, "data": encoded}},
                    ],
                }
            ],
            "generationConfig": _generation_config(model, max_tokens),
        }
        resp = await send_with_retries(
            lambda c: c.post(url, headers=headers, json=payload),
            timeout_seconds=self._timeout,
            max_retries=self._max_retries,
            client=self._client,
            retry_timeouts=self._retry_timeouts,
        )
        try:
            text = resp.json()["candidates"][0]["content"]["parts"][0]["text"]
            return StructuredResult(raw_text=str(text), provider=self.name, model=model)
        except (ValueError, KeyError, IndexError) as exc:
            raise ProviderError(
                "AI_PROVIDER_UNAVAILABLE", "Vision AI returned malformed payload.", status_code=502
            ) from exc
