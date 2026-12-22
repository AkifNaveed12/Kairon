import asyncio
import logging
from collections.abc import Awaitable, Callable
from dataclasses import dataclass
from typing import Protocol

import httpx

log = logging.getLogger(__name__)


class ProviderError(Exception):
    """Raised by an AI provider adapter on timeout, upstream 5xx/429, or missing credentials."""

    def __init__(self, code: str, message: str, *, status_code: int = 502) -> None:
        super().__init__(message)
        self.code = code
        self.message = message
        self.status_code = status_code


@dataclass(frozen=True)
class TranscriptResult:
    text: str
    provider: str
    model: str
    language: str | None = None
    duration_seconds: float | None = None


@dataclass(frozen=True)
class StructuredResult:
    raw_text: str
    provider: str
    model: str


MAX_RETRY_AFTER_SECONDS = 10.0


def _retry_after(resp: httpx.Response) -> float:
    """Seconds the provider asked us to wait (Groq per-minute token limit); capped so a request never hangs."""
    try:
        return min(float(resp.headers.get("retry-after", 0)), MAX_RETRY_AFTER_SECONDS)
    except ValueError:
        return 0.0


async def send_with_retries(
    send_once: Callable[[httpx.AsyncClient], Awaitable[httpx.Response]],
    *,
    timeout_seconds: float,
    max_retries: int,
    client: httpx.AsyncClient | None = None,
    retry_timeouts: bool = True,
) -> httpx.Response:
    """Executes one provider HTTP call with bounded backoff on 429/5xx/timeouts.

    `retry_timeouts=False` gives up on the first timeout: a slow vision model rarely answers faster on a second try,
    so the caller moves to its next model instead of waiting out the same timeout again."""
    last_err: ProviderError | None = None
    for attempt in range(max_retries + 1):
        wait = 0.25 * (attempt + 1)
        try:
            if client is not None:
                resp = await send_once(client)
            else:
                async with httpx.AsyncClient(timeout=timeout_seconds) as owned_client:
                    resp = await send_once(owned_client)
            if resp.status_code in {429, 500, 502, 503, 504}:
                last_err = ProviderError("AI_PROVIDER_UNAVAILABLE", "AI service is temporarily busy.", status_code=503)
                wait = max(wait, _retry_after(resp))
            elif resp.status_code >= 400:
                # Upstream body names the cause (e.g. a retired model id); never contains our key.
                log.warning("AI provider rejected request: %s %s", resp.status_code, resp.text[:300])
                raise ProviderError("AI_PROVIDER_UNAVAILABLE", "AI request could not be processed.", status_code=502)
            else:
                return resp
        except httpx.TimeoutException:
            last_err = ProviderError("AI_PROVIDER_TIMEOUT", "AI service timed out. Try again.", status_code=504)
            if not retry_timeouts:
                raise last_err from None
        except httpx.HTTPError:
            last_err = ProviderError("AI_PROVIDER_UNAVAILABLE", "Could not reach AI service.", status_code=503)

        if attempt < max_retries:
            await asyncio.sleep(wait)

    raise last_err or ProviderError("AI_PROVIDER_UNAVAILABLE", "AI service is unavailable.", status_code=503)


class AIProvider(Protocol):
    name: str

    async def transcribe(
        self, audio: bytes, *, mime_type: str, filename: str, language: str | None = None
    ) -> TranscriptResult: ...

    async def generate_structured(
        self, *, system_prompt: str, user_data: str, model: str, max_tokens: int = 800
    ) -> StructuredResult: ...

    async def analyze_document(
        self, *, data: bytes, mime_type: str, system_prompt: str, user_prompt: str, model: str, max_tokens: int = 1600
    ) -> StructuredResult: ...
