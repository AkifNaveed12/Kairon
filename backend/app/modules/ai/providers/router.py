from app.core.config import get_settings
from app.modules.ai.providers.base import AIProvider, ProviderError, StructuredResult, TranscriptResult
from app.modules.ai.providers.gemini import GeminiProvider
from app.modules.ai.providers.groq import GroqProvider


class ModelRouter:
    """Routes STT and structured LLM calls with provider fallback configured strictly via Settings (B6)."""

    def __init__(
        self,
        *,
        stt_provider: AIProvider | None,
        primary_llm: AIProvider | None,
        fallback_llm: AIProvider | None,
        fast_model: str,
        fallback_model: str,
    ) -> None:
        self._stt = stt_provider
        self._primary = primary_llm
        self._fallback = fallback_llm
        self._fast_model = fast_model
        self._fallback_model = fallback_model

    async def transcribe(
        self, audio: bytes, *, mime_type: str, filename: str, language: str | None = None
    ) -> TranscriptResult:
        if self._stt is None:
            raise ProviderError("AI_PROVIDER_UNAVAILABLE", "Voice transcription is not configured.", status_code=503)
        return await self._stt.transcribe(audio, mime_type=mime_type, filename=filename, language=language)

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
                last_err = exc
        raise last_err or ProviderError("AI_PROVIDER_UNAVAILABLE", "Voice parsing is not configured.", status_code=503)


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
    return ModelRouter(
        stt_provider=groq,
        primary_llm=groq,
        fallback_llm=gemini,
        fast_model=s.ai_fast_model,
        fallback_model=s.ai_gemini_model,
    )
