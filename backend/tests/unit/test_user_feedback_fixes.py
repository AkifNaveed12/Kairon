"""User-feedback fixes (2026-12-11): bounded vision latency, interactive job failures, bulk link import."""

import asyncio
import zlib
from contextlib import asynccontextmanager
from types import SimpleNamespace
from typing import Any
from uuid import uuid4

import httpx
import pytest

from app.core.config import Settings
from app.core.errors import AppError
from app.modules.ai.providers.base import ProviderError, StructuredResult
from app.modules.ai.providers.gemini import GeminiProvider
from app.modules.ai.providers.router import ModelRouter
from app.modules.jobs.domain import INTERACTIVE_JOB_TYPES, pool_for_job_type, provider_for_job_type
from app.modules.resources import importer
from app.workers import runner

# --- vision latency -------------------------------------------------------------------------------------------------


async def test_vision_provider_does_not_retry_a_timed_out_model() -> None:
    calls = 0

    async def slow(request: httpx.Request) -> httpx.Response:
        nonlocal calls
        calls += 1
        raise httpx.ReadTimeout("slow", request=request)

    def gemini(retry_timeouts: bool) -> GeminiProvider:
        return GeminiProvider(
            api_key="k",
            max_retries=2,
            retry_timeouts=retry_timeouts,
            client=httpx.AsyncClient(transport=httpx.MockTransport(slow)),
        )

    with pytest.raises(ProviderError) as err:
        await gemini(False).analyze_document(
            data=b"x", mime_type="image/png", system_prompt="s", user_prompt="u", model="m"
        )
    assert err.value.code == "AI_PROVIDER_TIMEOUT" and calls == 1

    calls = 0
    with pytest.raises(ProviderError):
        await gemini(True).analyze_document(
            data=b"x", mime_type="image/png", system_prompt="s", user_prompt="u", model="m"
        )
    assert calls == 3  # text/LLM callers keep the old retry-on-timeout behaviour


async def test_vision_busy_model_is_still_retried_before_moving_on() -> None:
    calls = 0

    async def busy_then_ok(request: httpx.Request) -> httpx.Response:
        nonlocal calls
        calls += 1
        if calls == 1:
            return httpx.Response(503, json={}, request=request)
        return httpx.Response(200, json={"candidates": [{"content": {"parts": [{"text": "{}"}]}}]}, request=request)

    provider = GeminiProvider(
        api_key="k",
        max_retries=2,
        retry_timeouts=False,
        client=httpx.AsyncClient(transport=httpx.MockTransport(busy_then_ok)),
    )
    res = await provider.analyze_document(
        data=b"x", mime_type="image/png", system_prompt="s", user_prompt="u", model="m"
    )
    assert res.raw_text == "{}" and calls == 2


class _FakeVision:
    """Vision provider whose per-model behaviour is scripted: a delay in seconds, or an exception."""

    name = "gemini"

    def __init__(self, script: dict[str, float | Exception]) -> None:
        self.script = script
        self.tried: list[str] = []

    async def analyze_document(self, *, model: str, **_: Any) -> StructuredResult:
        self.tried.append(model)
        step = self.script[model]
        if isinstance(step, Exception):
            raise step
        await asyncio.sleep(step)
        return StructuredResult(raw_text="{}", provider=self.name, model=model)


def _router(fake: _FakeVision, models: tuple[str, ...], budget: float | None) -> ModelRouter:
    return ModelRouter(
        stt_provider=None,
        primary_llm=None,
        fallback_llm=None,
        fast_model="f",
        fallback_model=models[0],
        vision_provider=fake,  # type: ignore[arg-type]
        vision_fallback_models=models[1:],
        vision_budget_seconds=budget,
    )


async def test_vision_chain_moves_on_after_a_timeout_and_returns_the_next_model() -> None:
    timeout = ProviderError("AI_PROVIDER_TIMEOUT", "AI service timed out. Try again.", status_code=504)
    fake = _FakeVision({"a": timeout, "b": 0.0, "c": 0.0})
    res = await _router(fake, ("a", "b", "c"), budget=60).analyze_document(
        data=b"x", mime_type="image/png", system_prompt="s", user_prompt="u"
    )
    assert res.model == "b" and fake.tried == ["a", "b"]


async def test_vision_chain_stops_at_the_total_budget(monkeypatch: pytest.MonkeyPatch) -> None:
    from app.modules.ai.providers import router as router_mod

    monkeypatch.setattr(router_mod, "MIN_VISION_ATTEMPT_SECONDS", 0.05)
    fake = _FakeVision({"a": 5.0, "b": 5.0, "c": 5.0})
    loop = asyncio.get_running_loop()
    started = loop.time()
    with pytest.raises(ProviderError) as err:
        await _router(fake, ("a", "b", "c"), budget=0.3).analyze_document(
            data=b"x", mime_type="image/png", system_prompt="s", user_prompt="u"
        )
    assert err.value.code == "AI_PROVIDER_TIMEOUT"
    assert loop.time() - started < 1.0  # never waits out a 5 s model, let alone three
    assert fake.tried == ["a"]  # the first model used the whole budget; no doomed attempt was started


async def test_vision_without_a_budget_keeps_the_old_unbounded_chain() -> None:
    busy = ProviderError("AI_PROVIDER_UNAVAILABLE", "busy", status_code=503)
    fake = _FakeVision({"a": busy, "b": busy, "c": 0.0})
    res = await _router(fake, ("a", "b", "c"), budget=None).analyze_document(
        data=b"x", mime_type="image/png", system_prompt="s", user_prompt="u"
    )
    assert res.model == "c" and fake.tried == ["a", "b", "c"]


def test_vision_defaults_drop_the_slow_latest_alias() -> None:
    s = Settings.model_fields
    assert s["ai_vision_timeout_seconds"].default == 60.0
    assert s["ai_vision_budget_seconds"].default == 150.0
    fallbacks = s["ai_gemini_vision_fallback_models"].default
    assert fallbacks == ["gemini-3.6-flash", "gemini-3.1-flash-lite"]
    assert all(m.startswith("gemini-3") for m in fallbacks)  # all get thinkingLevel=low


# --- interactive jobs fail fast -------------------------------------------------------------------------------------


def test_import_jobs_are_routed_and_interactive() -> None:
    assert pool_for_job_type("resources.import") == "ai"
    assert provider_for_job_type("resources.import") == "gemini"
    assert INTERACTIVE_JOB_TYPES == {"roadmap.extract", "resources.import"}
    assert "timetable.extract" not in INTERACTIVE_JOB_TYPES  # it records its own failure on the import row


def test_job_error_message_is_readable_for_interactive_jobs_only() -> None:
    busy = ProviderError("AI_PROVIDER_UNAVAILABLE", "AI service is temporarily busy.", status_code=503)
    assert runner._job_error_message("roadmap.extract", busy) == "AI service is temporarily busy."
    invalid = AppError(422, "AI_OUTPUT_INVALID", "Try simplifying the input.")
    assert runner._job_error_message("resources.import", invalid) == "Try simplifying the input."
    leaked = runner._job_error_message("roadmap.extract", KeyError("proposal_id"))
    assert "proposal_id" not in leaked and "Try again" in leaked
    assert runner._job_error_message("schedule.generate", busy) == "ProviderError: AI service is temporarily busy."


@pytest.mark.parametrize(
    ("job_type", "expect_permanent"),
    [("roadmap.extract", True), ("resources.import", True), ("calendar.sync", False)],
)
async def test_transient_failure_dead_letters_interactive_jobs_but_requeues_others(
    monkeypatch: pytest.MonkeyPatch, job_type: str, expect_permanent: bool
) -> None:
    job = SimpleNamespace(id=uuid4(), type=job_type, pool="ai", attempts=1, max_attempts=3)
    failures: list[tuple[str, bool]] = []

    async def _claim(_db: Any, _worker: str, **_kw: Any) -> Any:
        return job

    async def _execute(_db: Any, _job: Any, **_kw: Any) -> dict[str, Any]:
        raise ProviderError("AI_PROVIDER_UNAVAILABLE", "AI service is temporarily busy.", status_code=503)

    async def _fail(_db: Any, _job: Any, err: str, *, permanent: bool = False) -> None:
        failures.append((err, permanent))

    monkeypatch.setattr(runner.jobs_service, "claim_next", _claim)
    monkeypatch.setattr(runner, "_execute_job", _execute)
    monkeypatch.setattr(runner.jobs_service, "mark_failed", _fail)

    class _Db:
        async def execute(self, *_a: Any, **_k: Any) -> Any:
            return SimpleNamespace(scalar_one=lambda: job, scalar_one_or_none=lambda: job)

    class _Sessionmaker:
        @asynccontextmanager
        async def begin(self) -> Any:
            yield _Db()

    await runner.process_one(_Sessionmaker(), "w", job_id=job.id, heartbeat_seconds=0)  # type: ignore[arg-type]
    assert len(failures) == 1
    err, permanent = failures[0]
    assert permanent is expect_permanent
    assert (err == "AI service is temporarily busy.") is expect_permanent


# --- link import: text ----------------------------------------------------------------------------------------------


def _urls(found: list[importer.FoundLink]) -> list[str | None]:
    return [f.url for f in found]


def test_text_import_finds_bare_markdown_and_bookmark_links_with_titles() -> None:
    text = """Reading list:
    1. https://fastapi.tiangolo.com/tutorial/.
    2. See (https://docs.python.org/3/library/asyncio.html), then
    [SQLAlchemy tutorial](https://docs.sqlalchemy.org/en/20/tutorial/)
    <DT><A HREF="https://www.postgresql.org/docs/" ADD_DATE="1">PostgreSQL &amp; docs</A>
    https://en.wikipedia.org/wiki/Python_(programming_language)
    """
    found = importer.extract_links_from_text(text)
    assert _urls(found) == [
        "https://www.postgresql.org/docs/",
        "https://docs.sqlalchemy.org/en/20/tutorial/",
        "https://fastapi.tiangolo.com/tutorial/",
        "https://docs.python.org/3/library/asyncio.html",
        "https://en.wikipedia.org/wiki/Python_(programming_language)",
    ]
    titles = {f.url: f.title for f in found}
    assert titles["https://www.postgresql.org/docs/"] == "PostgreSQL & docs"
    assert titles["https://docs.sqlalchemy.org/en/20/tutorial/"] == "SQLAlchemy tutorial"
    assert titles["https://fastapi.tiangolo.com/tutorial/"] is None  # the server names it after the host


def test_text_import_rejects_unsafe_and_dedupes_and_caps() -> None:
    text = "javascript:alert(1) file:///etc/passwd https://user:pw@evil.com/x https://Docs.Python.org/a https://docs.python.org/a"
    assert _urls(importer.extract_links_from_text(text)) == ["https://docs.python.org/a"]
    many = " ".join(f"https://site{i}.example.com/" for i in range(80))
    assert len(importer.extract_links_from_text(many)) == importer.MAX_IMPORT_LINKS
    assert importer.extract_links_from_text("just a list of book titles") == []


# --- link import: PDF -----------------------------------------------------------------------------------------------


def _pdf(objects: list[bytes]) -> bytes:
    out = b"%PDF-1.5\n"
    for i, body in enumerate(objects, 1):
        out += f"{i} 0 obj\n".encode() + body + b"\nendobj\n"
    return out + b"trailer\n<< /Root 1 0 R >>\n%%EOF\n"


def test_pdf_import_reads_link_annotations_plain_and_compressed() -> None:
    plain_annot = b"<< /Type /Annot /Subtype /Link /A << /S /URI /URI (https://fastapi.tiangolo.com/) >> >>"
    escaped = rb"<< /A << /S /URI /URI (https://example.com/a\(b\)) >> >>"
    hidden = b"<< /A << /S /URI /URI (https://docs.sqlalchemy.org/en/20/) >> >>"
    packed = zlib.compress(hidden)
    stream = b"<< /Type /ObjStm /Filter /FlateDecode /Length " + str(len(packed)).encode() + b" >>\nstream\n"
    stream += packed + b"\nendstream"
    text = b"<< /Length 60 >>\nstream\nBT (Read: https://www.postgresql.org/docs/) Tj ET\nendstream"
    found = importer.extract_links_from_pdf(_pdf([plain_annot, escaped, stream, text]))
    assert set(_urls(found)) == {
        "https://fastapi.tiangolo.com/",
        "https://example.com/a(b)",
        "https://docs.sqlalchemy.org/en/20/",
        "https://www.postgresql.org/docs/",
    }


def test_pdf_import_survives_corrupt_streams_and_bounds_inflation() -> None:
    corrupt = b"<< /Filter /FlateDecode >>\nstream\nnot-zlib-data\nendstream"
    bomb = zlib.compress(b"A" * (20 * 1024 * 1024))
    big = b"<< /Filter /FlateDecode >>\nstream\n" + bomb + b"\nendstream"
    assert importer.extract_links_from_pdf(_pdf([corrupt, big])) == []
    assert importer._MAX_PDF_STREAM_BYTES <= 5 * 1024 * 1024


# --- link import: AI output -----------------------------------------------------------------------------------------


def test_model_links_keep_real_urls_and_untitled_books_and_drop_unsafe() -> None:
    raw = """```json
    {"links": [
      {"title": "Clean Code", "url": null, "type": "book"},
      {"title": "FastAPI docs", "url": "https://fastapi.tiangolo.com/", "type": "docs"},
      {"title": "Bad", "url": "javascript:alert(1)", "type": "website"},
      {"title": null, "url": null, "type": "website"},
      {"title": "Lecture", "url": "https://youtu.be/abc", "type": "website"}
    ]}
    ```"""
    found = importer.parse_model_links(raw)
    assert [(f.title, f.url) for f in found] == [
        ("Clean Code", None),
        ("FastAPI docs", "https://fastapi.tiangolo.com/"),
        ("Lecture", "https://youtu.be/abc"),
    ]
    with pytest.raises(AppError) as err:
        importer.parse_model_links("not json")
    assert err.value.code == "AI_OUTPUT_INVALID"


@pytest.mark.parametrize(
    ("url", "suggested", "expected"),
    [
        ("https://www.youtube.com/watch?v=1", "docs", "video"),
        ("https://youtu.be/1", None, "video"),
        ("https://notyoutube.com/x", None, "website"),
        ("https://fastapi.tiangolo.com/", "docs", "docs"),
        ("https://fastapi.tiangolo.com/", "pdf", "website"),
        (None, None, "book"),
        (None, "course", "course"),
    ],
)
def test_resource_type_inference(url: str | None, suggested: str | None, expected: str) -> None:
    assert importer._resource_type(url, suggested) == expected


# --- link import: HTTP endpoint -------------------------------------------------------------------------------------


@pytest.fixture
def import_api(monkeypatch: pytest.MonkeyPatch) -> dict[str, Any]:
    """Stubs the DB, ownership checks, queue and background runner behind POST /resources/import."""
    from app.modules.resources import router as resources_router

    seen: dict[str, Any] = {"background": [], "enqueued": [], "owned": []}

    class _Sessionmaker:
        @asynccontextmanager
        async def begin(self) -> Any:
            yield SimpleNamespace()

    async def fake_import_text(_db: Any, user_id: Any, text: str, goal_id: Any) -> dict[str, Any]:
        seen["text"] = (text, goal_id)
        return {
            "resources": [
                {
                    "id": str(uuid4()),
                    "title": "fastapi.tiangolo.com",
                    "url": "https://fastapi.tiangolo.com/",
                    "type": "website",
                }
            ],
            "created_count": 1,
            "linked_count": 0,
        }

    async def fake_get_owned(_db: Any, model: Any, obj_id: Any, _user: Any, _code: str) -> Any:
        seen["owned"].append(model.__name__)
        return SimpleNamespace(id=obj_id, status=seen.get("file_status", "uploaded"))

    async def fake_enqueue(_db: Any, _user: Any, job_type: str, payload: dict[str, Any], **_: Any) -> Any:
        seen["enqueued"].append((job_type, payload))
        return SimpleNamespace(id=uuid4(), status="queued")

    async def fake_background(job_id: Any, **_: Any) -> None:
        seen["background"].append(job_id)

    monkeypatch.setattr(resources_router, "get_sessionmaker", lambda: _Sessionmaker())
    monkeypatch.setattr(resources_router.importer, "import_from_text", fake_import_text)
    monkeypatch.setattr(resources_router, "get_owned", fake_get_owned)
    monkeypatch.setattr(resources_router.jobs_service, "enqueue", fake_enqueue)
    monkeypatch.setattr(resources_router, "process_job_in_background", fake_background)
    return seen


def test_import_endpoint_saves_pasted_links_at_once(client: Any, make_token: Any, import_api: dict[str, Any]) -> None:
    goal_id = str(uuid4())
    r = client.post(
        "/api/v1/resources/import",
        headers={"Authorization": f"Bearer {make_token()}"},
        json={"text": "https://fastapi.tiangolo.com/", "goal_id": goal_id},
    )
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["status"] == "completed" and body["created_count"] == 1 and body["job_id"] is None
    assert body["resources"][0]["url"] == "https://fastapi.tiangolo.com/"
    assert import_api["text"][0] == "https://fastapi.tiangolo.com/" and str(import_api["text"][1]) == goal_id
    assert import_api["background"] == []


def test_import_endpoint_reads_a_file_in_a_background_job(
    client: Any, make_token: Any, import_api: dict[str, Any]
) -> None:
    file_id, goal_id = str(uuid4()), str(uuid4())
    r = client.post(
        "/api/v1/resources/import",
        headers={"Authorization": f"Bearer {make_token()}"},
        json={"file_id": file_id, "goal_id": goal_id},
    )
    assert r.status_code == 202, r.text
    assert r.json()["status"] == "queued" and r.json()["job_id"]
    assert import_api["owned"] == ["StoredFile", "Goal"]  # both must belong to the caller
    assert import_api["enqueued"] == [("resources.import", {"file_id": file_id, "goal_id": goal_id})]
    assert [str(j) for j in import_api["background"]] == [r.json()["job_id"]]


def test_import_endpoint_rejects_deleted_files_and_ambiguous_bodies(
    client: Any, make_token: Any, import_api: dict[str, Any]
) -> None:
    headers = {"Authorization": f"Bearer {make_token()}"}
    for body in ({}, {"text": "https://a.example.com/", "file_id": str(uuid4())}):
        r = client.post("/api/v1/resources/import", headers=headers, json=body)
        assert r.status_code == 422 and r.json()["error"]["message"] == "Paste links or attach one file."
    assert client.post("/api/v1/resources/import", headers=headers, json={"text": ""}).status_code == 422
    assert client.post("/api/v1/resources/import", headers=headers, json={"text": "x" * 50_001}).status_code == 422

    import_api["file_status"] = "deleted"
    r = client.post("/api/v1/resources/import", headers=headers, json={"file_id": str(uuid4())})
    assert r.status_code == 422 and "no longer available" in r.json()["error"]["message"]
    assert import_api["enqueued"] == [] and import_api["background"] == []

    assert client.post("/api/v1/resources/import", json={"text": "https://a.example.com/"}).status_code == 401


async def test_save_links_batches_new_rows_and_reuses_saved_urls(monkeypatch: pytest.MonkeyPatch) -> None:
    from app.modules.resources.models import Resource, ResourceLink

    user_id, goal_id = uuid4(), uuid4()
    saved = Resource(user_id=user_id, title="Python docs", url="https://docs.python.org/3/", type="docs")
    saved.id = uuid4()

    class _Db:
        def __init__(self) -> None:
            self.added: list[Any] = []
            self.flushes = 0

        async def execute(self, *_a: Any, **_k: Any) -> Any:
            return SimpleNamespace(scalars=lambda: [saved])

        def add_all(self, rows: Any) -> None:
            self.added.extend(rows)

        async def flush(self) -> None:
            self.flushes += 1
            for row in self.added:
                if isinstance(row, Resource) and getattr(row, "id", None) is None:
                    row.id = uuid4()

    relinked: list[Any] = []

    async def fake_owned(_db: Any, model: Any, obj_id: Any, *_: Any) -> Any:
        assert model.__name__ == "Goal" and obj_id == goal_id
        return SimpleNamespace(id=obj_id)

    async def fake_get_resource(_db: Any, _user: Any, rid: Any) -> Any:
        return SimpleNamespace(goal_ids=[], roadmap_item_ids=[])

    async def fake_set_links(_db: Any, _user: Any, rid: Any, body: Any) -> None:
        relinked.append((rid, body.goal_ids))

    monkeypatch.setattr(importer, "get_owned", fake_owned)
    monkeypatch.setattr(importer.resources_service, "get_resource", fake_get_resource)
    monkeypatch.setattr(importer.resources_service, "set_links", fake_set_links)

    db = _Db()
    links = [
        importer.FoundLink(title=None, url="https://docs.python.org/3/"),  # already saved: re-linked, not duplicated
        importer.FoundLink(title=None, url="https://www.youtube.com/watch?v=1"),
        importer.FoundLink(title="FastAPI tutorial", url="https://fastapi.tiangolo.com/tutorial/", type="docs"),
        importer.FoundLink(title="Clean Code", url=None, type="book"),
    ]
    out = await importer.save_links(db, user_id, links, goal_id)  # type: ignore[arg-type]

    assert out["created_count"] == 3 and out["linked_count"] == 1
    assert relinked == [(saved.id, [goal_id])]
    new = [r for r in db.added if isinstance(r, Resource)]
    assert [(r.title, r.type, r.provider) for r in new] == [
        ("youtube.com", "video", "youtube.com"),
        ("FastAPI tutorial", "docs", "fastapi.tiangolo.com"),
        ("Clean Code", "book", None),
    ]
    assert all(r.user_id == user_id for r in new)
    goal_links = [r for r in db.added if isinstance(r, ResourceLink)]
    assert {r.resource_id for r in goal_links} == {r.id for r in new} and {r.goal_id for r in goal_links} == {goal_id}
    assert db.flushes == 2  # one batched insert for resources, one for their goal links
    assert [r["title"] for r in out["resources"]] == ["Python docs", "youtube.com", "FastAPI tutorial", "Clean Code"]
