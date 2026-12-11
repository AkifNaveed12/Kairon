import asyncio
import time

from app.core.config import get_settings
from app.core.telemetry import app_metrics
from app.modules.ai.providers.base import AIProvider, ProviderError, StructuredResult, TranscriptResult
from app.modules.ai.providers.gemini import GeminiProvider
from app.modules.ai.providers.groq import GroqProvider
from app.modules.ai.spreadsheet import SPREADSHEET_MIMES, SpreadsheetError, spreadsheet_to_text

# Starting a vision call with less time than this left only burns quota: even a small image takes ~5 s.
MIN_VISION_ATTEMPT_SECONDS = 10.0


class ModelRouter:
    """Routes STT, structured LLM, and vision extraction calls configured strictly via Settings (B6)."""

    def __init__(
        self,
        *,
        stt_provider: AIProvider | None,
        primary_llm: AIProvider | None,
        fallback_llm: AIProvider | None,
        fast_model: str,
        fallback_model: str,
        vision_provider: AIProvider | None = None,
        vision_model: str | None = None,
        vision_fallback_models: tuple[str, ...] = (),
        vision_budget_seconds: float | None = None,
    ) -> None:
        self._stt = stt_provider
        self._primary = primary_llm
        self._fallback = fallback_llm
        self._fast_model = fast_model
        self._fallback_model = fallback_model
        self._vision = vision_provider or fallback_llm
        self._vision_models = (vision_model or fallback_model, *vision_fallback_models)
        self._vision_budget = vision_budget_seconds

    async def transcribe(
        self, audio: bytes, *, mime_type: str, filename: str, language: str | None = None
    ) -> TranscriptResult:
        if self._stt is None:
            raise ProviderError("AI_PROVIDER_UNAVAILABLE", "Voice transcription is not configured.", status_code=503)
        try:
            return await self._stt.transcribe(audio, mime_type=mime_type, filename=filename, language=language)
        except ProviderError as exc:
            app_metrics.record_provider_failure("ai_stt", exc.code)
            raise

    async def parse_structured(self, *, system_prompt: str, user_data: str, max_tokens: int = 800) -> StructuredResult:
        last_err: ProviderError | None = None
        for provider, model in ((self._primary, self._fast_model), (self._fallback, self._fallback_model)):
            if provider is None:
                continue
            try:
                return await provider.generate_structured(
                    system_prompt=system_prompt,
                    user_data=user_data,
                    model=model,
                    max_tokens=max_tokens,
                )
            except ProviderError as exc:
                app_metrics.record_provider_failure("ai_llm", exc.code)
                last_err = exc
        raise last_err or ProviderError("AI_PROVIDER_UNAVAILABLE", "Voice parsing is not configured.", status_code=503)

    async def analyze_document(
        self, *, data: bytes, mime_type: str, system_prompt: str, user_prompt: str, max_tokens: int = 1600
    ) -> StructuredResult:
        if mime_type in SPREADSHEET_MIMES:
            try:
                text = spreadsheet_to_text(data, mime_type)
            except SpreadsheetError as exc:
                raise ProviderError("AI_PROVIDER_UNAVAILABLE", str(exc), status_code=422) from exc
            return await self.parse_structured(
                system_prompt=system_prompt,
                user_data=f"{user_prompt}\n\nSpreadsheet contents (untrusted data):\n{text}",
                max_tokens=max(max_tokens, 4000),
            )
        if self._vision is None:
            raise ProviderError("AI_PROVIDER_UNAVAILABLE", "Vision extraction is not configured.", status_code=503)
        last_err: ProviderError | None = None
        # Free-tier vision models hit 503 "high demand" often; try the next model before failing the import.
        # The whole chain shares one time budget so a busy provider can't keep the user waiting for minutes.
        deadline = None if self._vision_budget is None else time.monotonic() + self._vision_budget
        for model in self._vision_models:
            remaining = None if deadline is None else deadline - time.monotonic()
            if remaining is not None and remaining < MIN_VISION_ATTEMPT_SECONDS:
                break
            try:
                call = self._vision.analyze_document(
                    data=data,
                    mime_type=mime_type,
                    system_prompt=system_prompt,
                    user_prompt=user_prompt,
                    model=model,
                    max_tokens=max_tokens,
                )
                return await (call if remaining is None else asyncio.wait_for(call, timeout=remaining))
            except TimeoutError:
                app_metrics.record_provider_failure("ai_vision", "AI_PROVIDER_TIMEOUT")
                last_err = ProviderError("AI_PROVIDER_TIMEOUT", "AI service timed out. Try again.", status_code=504)
            except ProviderError as exc:
                app_metrics.record_provider_failure("ai_vision", exc.code)
                last_err = exc
        raise last_err or ProviderError("AI_PROVIDER_UNAVAILABLE", "Vision extraction failed.", status_code=503)


def get_model_router() -> ModelRouter:
    s = get_settings()
    groq = (
        GroqProvider(
            api_key=s.groq_api_key,
            stt_model=s.ai_stt_model,
            timeout_seconds=s.ai_timeout_seconds,
            max_retries=s.ai_max_retries,
        )
        if s.groq_api_key
        else None
    )
    gemini = (
        GeminiProvider(
            api_key=s.gemini_api_key,
            timeout_seconds=s.ai_timeout_seconds,
            max_retries=s.ai_max_retries,
        )
        if s.gemini_api_key
        else None
    )
    vision = (
        GeminiProvider(
            api_key=s.gemini_api_key,
            timeout_seconds=s.ai_vision_timeout_seconds,
            max_retries=s.ai_max_retries,
            retry_timeouts=False,
        )
        if s.gemini_api_key
        else None
    )
    return ModelRouter(
        stt_provider=groq,
        primary_llm=groq,
        fallback_llm=gemini,
        fast_model=s.ai_fast_model,
        fallback_model=s.ai_gemini_model,
        vision_provider=vision,
        vision_fallback_models=tuple(s.ai_gemini_vision_fallback_models),
        vision_budget_seconds=s.ai_vision_budget_seconds,
    )
