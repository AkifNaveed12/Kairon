"""Excel/CSV timetable support and vision-model fallback (QA pass 2026-12-07)."""

import io
import json
import zipfile

import httpx
import pytest
from openpyxl import Workbook

from app.core.errors import AppError
from app.modules.ai.providers.base import ProviderError
from app.modules.ai.providers.gemini import GeminiProvider
from app.modules.ai.providers.groq import GroqProvider
from app.modules.ai.providers.router import ModelRouter
from app.modules.ai.spreadsheet import CSV_MIME, XLSX_MIME, spreadsheet_to_text
from app.modules.files.service import validate_timetable_upload


def _xlsx() -> bytes:
    wb = Workbook()
    ws = wb.active
    assert ws is not None
    ws.append(["", "8:30-9:00", "9:00-9:30", "9:30-10:00"])
    ws.append(["Mo", "Mobile App Dev (Lab)", None, None])
    ws.merge_cells("B2:D2")
    buf = io.BytesIO()
    wb.save(buf)
    return buf.getvalue()


def test_xlsx_merged_cells_are_copied_into_every_spanned_column() -> None:
    text = spreadsheet_to_text(_xlsx(), XLSX_MIME)
    assert "C1=Mo | C2=Mobile App Dev (Lab) | C3=Mobile App Dev (Lab) | C4=Mobile App Dev (Lab)" in text
    assert "8:30-9:00" in text


def test_csv_decodes_bom_and_rejects_binary() -> None:
    assert "C1=Mon | C2=08:30" in spreadsheet_to_text("﻿day,start\nMon,08:30\n".encode(), CSV_MIME)
    with pytest.raises(AppError):
        validate_timetable_upload("t.csv", "text/csv", b"a,b\x00c")


def test_upload_accepts_xlsx_and_windows_csv_mime_but_blocks_fakes_and_macros() -> None:
    mime, ext, _ = validate_timetable_upload("tt.xlsx", XLSX_MIME, _xlsx())
    assert (mime, ext) == (XLSX_MIME, ".xlsx")
    assert validate_timetable_upload("tt.csv", "application/vnd.ms-excel", b"a,b\n")[0] == CSV_MIME
    with pytest.raises(AppError):
        validate_timetable_upload("tt.xlsx", XLSX_MIME, b"PK\x03\x04not-a-zip")
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as zf:
        zf.writestr("xl/workbook.xml", "<x/>")
        zf.writestr("xl/vbaProject.bin", b"macro")
    with pytest.raises(AppError):
        validate_timetable_upload("tt.xlsx", XLSX_MIME, buf.getvalue())


async def test_router_sends_spreadsheets_to_the_text_model_not_vision() -> None:
    seen: list[str] = []

    async def groq_ok(request: httpx.Request) -> httpx.Response:
        seen.append(json.loads(request.content)["messages"][1]["content"])
        return httpx.Response(200, json={"choices": [{"message": {"content": '{"events": []}'}}]}, request=request)

    groq = GroqProvider(
        api_key="k", stt_model="w", max_retries=0, client=httpx.AsyncClient(transport=httpx.MockTransport(groq_ok))
    )
    router = ModelRouter(stt_provider=groq, primary_llm=groq, fallback_llm=None, fast_model="f", fallback_model="g")
    res = await router.analyze_document(data=_xlsx(), mime_type=XLSX_MIME, system_prompt="s", user_prompt="u")
    assert res.provider == "groq" and "Mobile App Dev (Lab)" in seen[0]


async def test_vision_falls_back_to_next_model_when_first_is_overloaded() -> None:
    async def handler(request: httpx.Request) -> httpx.Response:
        if "busy-model" in request.url.path:
            return httpx.Response(503, json={}, request=request)
        return httpx.Response(
            200, json={"candidates": [{"content": {"parts": [{"text": '{"events": []}'}]}}]}, request=request
        )

    gemini = GeminiProvider(
        api_key="k", max_retries=0, client=httpx.AsyncClient(transport=httpx.MockTransport(handler))
    )
    router = ModelRouter(
        stt_provider=None,
        primary_llm=None,
        fallback_llm=gemini,
        fast_model="f",
        fallback_model="busy-model",
        vision_fallback_models=("ok-model",),
    )
    res = await router.analyze_document(
        data=b"\xff\xd8\xff", mime_type="image/jpeg", system_prompt="s", user_prompt="u"
    )
    assert res.model == "ok-model"

    only_busy = ModelRouter(
        stt_provider=None, primary_llm=None, fallback_llm=gemini, fast_model="f", fallback_model="busy-model"
    )
    with pytest.raises(ProviderError):
        await only_busy.analyze_document(data=b"x", mime_type="image/jpeg", system_prompt="s", user_prompt="u")


async def test_provider_retry_honours_retry_after_header_capped(monkeypatch: pytest.MonkeyPatch) -> None:
    from app.modules.ai.providers import base

    sleeps: list[float] = []

    async def fake_sleep(s: float) -> None:
        sleeps.append(s)

    monkeypatch.setattr(base.asyncio, "sleep", fake_sleep)
    calls = 0

    async def handler(request: httpx.Request) -> httpx.Response:
        nonlocal calls
        calls += 1
        if calls == 1:
            return httpx.Response(429, headers={"retry-after": "3"}, request=request)
        if calls == 2:
            return httpx.Response(429, headers={"retry-after": "999"}, request=request)
        return httpx.Response(200, json={"choices": [{"message": {"content": "{}"}}]}, request=request)

    groq = GroqProvider(
        api_key="k", stt_model="w", max_retries=2, client=httpx.AsyncClient(transport=httpx.MockTransport(handler))
    )
    await groq.generate_structured(system_prompt="s", user_data="u", model="m")
    assert sleeps == [3.0, base.MAX_RETRY_AFTER_SECONDS]


def test_repeating_fixed_commitment_over_16h_is_rejected_as_am_pm_slip() -> None:
    from datetime import UTC, datetime, timedelta

    from app.modules.calendar.domain import EventSpec
    from app.modules.calendar.service import _validate

    start = datetime(2026, 12, 8, 6, 0, tzinfo=UTC)  # 11:00 Asia/Karachi
    slip = EventSpec(
        id=None,
        title="Classes",
        start_at=start,
        end_at=start + timedelta(hours=17, minutes=30),
        timezone="Asia/Karachi",
        weekdays=frozenset({2}),
    )
    with pytest.raises(AppError) as err:
        _validate(slip)
    assert "AM/PM" in (err.value.fields or {})["end_at"]
    _validate(
        EventSpec(
            id=None,
            title="Shift",
            start_at=start,
            end_at=start + timedelta(hours=12),
            timezone="Asia/Karachi",
            weekdays=frozenset({2}),
        )
    )
    _validate(
        EventSpec(id=None, title="Trip", start_at=start, end_at=start + timedelta(hours=20), timezone="Asia/Karachi")
    )  # one-off long events stay allowed
