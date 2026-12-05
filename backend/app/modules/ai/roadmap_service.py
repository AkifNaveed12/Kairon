import json
import time as pytime
from datetime import UTC, datetime
from typing import Any
from uuid import UUID, uuid5

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.errors import AppError
from app.modules.ai.models import AIProposal
from app.modules.ai.prompts.roadmap import (
    ASSISTANT_SYSTEM_PROMPT,
    ROADMAP_SYSTEM_PROMPT,
    build_assistant_user_message,
    build_roadmap_user_message,
)
from app.modules.ai.prompts.voice import has_injection_signal
from app.modules.ai.providers.base import ProviderError
from app.modules.ai.providers.router import ModelRouter
from app.modules.ai.schemas.roadmap import (
    AssistantIn,
    AssistantOut,
    ModelAssistantOutput,
    ModelRoadmapItem,
    ModelRoadmapOutput,
    ModelRoadmapResource,
    RoadmapExtractIn,
    RoadmapExtractJobOut,
)
from app.modules.ai.schemas.voice import ProposalConfirmIn, ProposalConfirmOut
from app.modules.ai.service import (
    _DISALLOWED_TEXT_MARKERS,
    PROPOSAL_TTL,
    _enforce_daily_budget,
    _record_interaction,
    _strip_json_fence,
)
from app.modules.files.models import StoredFile
from app.modules.files.storage import PrivateStorageClient
from app.modules.goals import service as goals_service
from app.modules.goals.models import Goal
from app.modules.goals.schemas import GoalCreate
from app.modules.jobs import service as jobs_service
from app.modules.rescheduling import service as rescheduling_service
from app.modules.resources import service as resources_service
from app.modules.resources.domain import normalize_url
from app.modules.resources.models import Resource
from app.modules.resources.schemas import LinksUpdate, ResourceCreate
from app.modules.roadmaps import domain as roadmap_domain
from app.modules.roadmaps import service as roadmaps_service
from app.modules.roadmaps.schemas import ItemCreate, Prerequisites, RoadmapCreate
from app.shared.ownership import get_owned

_REF_NAMESPACE = UUID("8b7d4160-3d21-4a57-b3fa-22496d6b47e1")


def _ref_uuid(ref: str) -> UUID:
    return uuid5(_REF_NAMESPACE, ref)


def _check_disallowed(text: str, *, message: str) -> None:
    lowered = text.lower()
    if any(marker in lowered for marker in _DISALLOWED_TEXT_MARKERS):
        raise AppError(422, "AI_OUTPUT_INVALID", message)


def validate_roadmap_output(
    raw_text: str,
    *,
    verified_goal_id: UUID | None,
    goal_title: str | None,
    source_url: str | None,
) -> dict[str, Any]:
    """Validates strict AI roadmap JSON, breaks duplicates, and rejects cycles/unsafe links."""
    try:
        parsed = ModelRoadmapOutput.model_validate(json.loads(_strip_json_fence(raw_text)))
    except Exception as exc:
        raise AppError(
            422, "AI_OUTPUT_INVALID", "AI couldn’t structure that roadmap cleanly. Try simplifying the input."
        ) from exc

    all_text = " ".join(
        [
            parsed.summary,
            parsed.roadmap.title,
            parsed.roadmap.description or "",
            *(f"{i.title} {i.description or ''}" for i in parsed.roadmap.items),
        ]
    )
    _check_disallowed(all_text, message="Roadmap draft contained disallowed content.")

    # Deduplicate items by (parent_ref, normalized title) while remapping refs for children & depends_on.
    seen_title_keys: dict[tuple[str | None, str], str] = {}
    ref_remap: dict[str, str] = {}
    kept_items: list[ModelRoadmapItem] = []
    for item in parsed.roadmap.items[: roadmap_domain.MAX_ITEMS]:
        mapped_parent = ref_remap.get(item.parent_ref, item.parent_ref) if item.parent_ref else None
        key = (mapped_parent, item.title.lower())
        if key in seen_title_keys:
            ref_remap[item.ref] = seen_title_keys[key]
            continue
        if item.ref in ref_remap:
            continue
        seen_title_keys[key] = item.ref
        ref_remap[item.ref] = item.ref
        kept_items.append(item.model_copy(update={"parent_ref": mapped_parent}))

    kept_refs = {item.ref for item in kept_items}
    normalized_items: list[ModelRoadmapItem] = []
    for item in kept_items:
        parent_ref = item.parent_ref if item.parent_ref in kept_refs and item.parent_ref != item.ref else None
        deps = list(
            dict.fromkeys(
                ref_remap.get(dep, dep)
                for dep in item.depends_on
                if ref_remap.get(dep, dep) in kept_refs and ref_remap.get(dep, dep) != item.ref
            )
        )
        normalized_items.append(item.model_copy(update={"parent_ref": parent_ref, "depends_on": deps}))

    # Reuse roadmaps.domain graph invariants (cycle & nesting depth enforcement).
    parents_map = {_ref_uuid(i.ref): (_ref_uuid(i.parent_ref) if i.parent_ref else None) for i in normalized_items}
    edges_map: dict[UUID, list[UUID]] = {
        _ref_uuid(i.ref): [_ref_uuid(d) for d in i.depends_on] for i in normalized_items
    }
    for item in normalized_items:
        u = _ref_uuid(item.ref)
        p = parents_map[u]
        if p is not None and roadmap_domain.parent_creates_cycle(parents_map, u, p):
            raise AppError(422, "AI_OUTPUT_INVALID", "Proposed roadmap stages contain a circular parent hierarchy.")
        if roadmap_domain.depth(parents_map, u) > roadmap_domain.MAX_DEPTH:
            raise AppError(422, "AI_OUTPUT_INVALID", "Proposed roadmap exceeds maximum nesting depth.")
        if roadmap_domain.prerequisites_create_cycle(edges_map, u, edges_map[u]):
            raise AppError(422, "AI_OUTPUT_INVALID", "Proposed roadmap contains circular dependencies.")

    # Safe http(s)-only deduplicated resources.
    resources: list[dict[str, str | None]] = []
    seen_urls: set[str] = set()
    candidates = list(parsed.roadmap.resources)
    if source_url:
        candidates.append(ModelRoadmapResource(title="Imported syllabus link", url=source_url, type="website"))
    for res in candidates:
        if not res.url:
            continue
        try:
            safe_url = normalize_url(res.url)
        except ValueError:
            continue
        url_key = safe_url.lower()
        if url_key in seen_urls:
            continue
        seen_urls.add(url_key)
        resources.append({"title": res.title, "url": safe_url, "type": res.type})

    needs_clarification = parsed.needs_clarification or len(normalized_items) == 0
    clarification_q = parsed.clarification_question
    if needs_clarification and not clarification_q:
        clarification_q = "Add a few specific modules or topics so Kairon can organize clearer stages."

    return {
        "goal_id": str(verified_goal_id) if verified_goal_id else None,
        "goal_title": goal_title,
        "title": parsed.roadmap.title,
        "description": parsed.roadmap.description,
        "items": [i.model_dump(mode="json") for i in normalized_items],
        "resources": resources,
        "needs_clarification": needs_clarification,
        "clarification_question": clarification_q,
        "_meta_summary": parsed.summary,
        "_meta_confidence": parsed.confidence,
    }


async def start_extract_roadmap(
    db: AsyncSession,
    user_id: UUID,
    body: RoadmapExtractIn,
) -> tuple[RoadmapExtractJobOut, dict[str, Any]]:
    raw_text = body.text or body.context
    if not raw_text and body.file_id is None and body.source_url is None:
        raise AppError(
            422,
            "VALIDATION_ERROR",
            "Provide syllabus text, a curriculum link, or a file.",
            {"text": "Enter notes or attach a syllabus file."},
        )

    goal_title = body.goal
    if body.goal_id is not None:
        goal = await get_owned(db, Goal, body.goal_id, user_id, "GOAL_NOT_FOUND")
        goal_title = goal_title or goal.title

    safe_url: str | None = None
    if body.source_url:
        try:
            safe_url = normalize_url(body.source_url)
        except ValueError as exc:
            raise AppError(422, "VALIDATION_ERROR", str(exc), {"source_url": str(exc)}) from exc

    if body.file_id is not None:
        stored = await get_owned(db, StoredFile, body.file_id, user_id, "FILE_NOT_FOUND")
        if stored.status == "deleted":
            raise AppError(422, "VALIDATION_ERROR", "That file is no longer available.", {"file_id": "File deleted."})

    await _enforce_daily_budget(db, user_id, interaction_type="roadmap_extract")
    payload = {
        "goal_id": str(body.goal_id) if body.goal_id else None,
        "goal_title": goal_title,
        "text": raw_text,
        "file_id": str(body.file_id) if body.file_id else None,
        "source_url": safe_url,
    }
    job = await jobs_service.enqueue(db, user_id, "roadmap.extract", payload=payload)
    return RoadmapExtractJobOut(job_id=job.id, status=job.status), payload


async def extract_roadmap_job(
    db: AsyncSession,
    user_id: UUID,
    payload: dict[str, Any],
    *,
    storage: PrivateStorageClient,
    router: ModelRouter,
) -> dict[str, object]:
    started = pytime.perf_counter()
    goal_id = UUID(str(payload["goal_id"])) if payload.get("goal_id") else None
    goal_title = str(payload["goal_title"]) if payload.get("goal_title") else None
    text = str(payload["text"]) if payload.get("text") else None
    source_url = str(payload["source_url"]) if payload.get("source_url") else None
    file_id = UUID(str(payload["file_id"])) if payload.get("file_id") else None

    injection_flagged = bool(text and has_injection_signal(text))
    user_msg = build_roadmap_user_message(goal=goal_title, text=text, source_url=source_url)
    input_meta: dict[str, Any] = {
        "has_file": file_id is not None,
        "text_chars": len(text or ""),
        "injection_signal": injection_flagged,
    }

    try:
        if file_id is not None:
            stored = await get_owned(db, StoredFile, file_id, user_id, "FILE_NOT_FOUND")
            s = get_settings()
            raw_bytes = await storage.download_bytes(
                s.storage_bucket_uploads, stored.storage_path, max_bytes=s.upload_max_bytes
            )
            if not raw_bytes or len(raw_bytes) > s.upload_max_bytes:
                raise AppError(422, "VALIDATION_ERROR", "Uploaded syllabus file could not be read.")
            stored.status = "processed"
            llm = await router.analyze_document(
                data=raw_bytes,
                mime_type=stored.mime,
                system_prompt=ROADMAP_SYSTEM_PROMPT,
                user_prompt=user_msg,
                max_tokens=1600,
            )
        else:
            llm = await router.parse_structured(
                system_prompt=ROADMAP_SYSTEM_PROMPT,
                user_data=user_msg,
                max_tokens=1600,
            )
    except (ProviderError, AppError) as exc:
        code = exc.code if isinstance(exc, (ProviderError, AppError)) else "AI_PROVIDER_UNAVAILABLE"
        await _record_interaction(
            db,
            user_id=user_id,
            interaction_type="roadmap_extract",
            provider="router",
            model="none",
            input_metadata=input_meta,
            output_data={"error_code": code},
            status="failed",
            started_at=started,
        )
        raise

    try:
        validated = validate_roadmap_output(
            llm.raw_text, verified_goal_id=goal_id, goal_title=goal_title, source_url=source_url
        )
    except AppError as exc:
        await _record_interaction(
            db,
            user_id=user_id,
            interaction_type="roadmap_extract",
            provider=llm.provider,
            model=llm.model,
            input_metadata=input_meta,
            output_data={"error_code": exc.code},
            status="rejected",
            started_at=started,
        )
        raise

    summary = str(validated.pop("_meta_summary"))
    confidence = float(validated.pop("_meta_confidence"))
    proposal = AIProposal(
        user_id=user_id,
        proposal_type="roadmap",
        source="roadmap_ai",
        status="pending_confirmation",
        confidence=confidence,
        summary=summary,
        payload=validated,
        expires_at=datetime.now(UTC) + PROPOSAL_TTL,
    )
    db.add(proposal)
    await db.flush()

    await _record_interaction(
        db,
        user_id=user_id,
        interaction_type="roadmap_extract",
        provider=llm.provider,
        model=llm.model,
        input_metadata=input_meta,
        output_data={"proposal_id": str(proposal.id), "items_count": len(validated["items"])},
        status="succeeded",
        started_at=started,
    )
    return {
        "proposal_id": str(proposal.id),
        "status": proposal.status,
        "items_count": len(validated["items"]),
        "resources_count": len(validated["resources"]),
    }


async def confirm_roadmap_proposal(
    db: AsyncSession, user_id: UUID, proposal: AIProposal, body: ProposalConfirmIn
) -> ProposalConfirmOut:
    p = proposal.payload
    raw_goal_id = body.goal_id or (UUID(str(p["goal_id"])) if p.get("goal_id") else None)
    if raw_goal_id is None:
        g_title = body.goal_title or p.get("goal_title") or body.title or p["title"]
        goal = await goals_service.create_goal(db, user_id, GoalCreate(title=str(g_title)[:120]))
        goal_id = goal.id
    else:
        await goals_service.get_goal(db, user_id, raw_goal_id)
        goal_id = raw_goal_id

    roadmap_title = (body.title or str(p["title"]))[:120]
    roadmap_desc_raw = body.description if body.description is not None else p.get("description")
    roadmap_desc = str(roadmap_desc_raw)[:400] if roadmap_desc_raw else None

    roadmap = await roadmaps_service.create_roadmap(
        db,
        user_id,
        RoadmapCreate(goal_id=goal_id, title=roadmap_title, description=roadmap_desc),
    )

    items_raw: list[dict[str, Any]] = list(p.get("items", []))
    selected = set(body.selected_refs) if body.selected_refs is not None else None
    if selected is not None:
        items_raw = [i for i in items_raw if i["ref"] in selected]

    # Insert parents before children in topological order.
    ref_to_uuid: dict[str, UUID] = {}
    remaining = list(items_raw)
    created_items = 0
    while remaining:
        progressed = False
        next_pass: list[dict[str, Any]] = []
        for item in remaining:
            parent_ref = item.get("parent_ref")
            if parent_ref is not None and parent_ref not in ref_to_uuid:
                # If user deselected parent, promote child to top-level safely.
                if selected is not None and parent_ref not in selected:
                    parent_ref = None
                elif any(r["ref"] == parent_ref for r in remaining):
                    next_pass.append(item)
                    continue
                else:
                    parent_ref = None
            created = await roadmaps_service.create_item(
                db,
                user_id,
                roadmap.id,
                ItemCreate(
                    parent_item_id=ref_to_uuid.get(parent_ref) if parent_ref else None,
                    title=str(item["title"])[:120],
                    description=item.get("description"),
                    estimated_minutes=item.get("estimated_minutes"),
                ),
            )
            ref_to_uuid[item["ref"]] = created.id
            created_items += 1
            progressed = True
        remaining = next_pass
        if not progressed and remaining:
            break

    for item in items_raw:
        item_uuid = ref_to_uuid.get(item["ref"])
        prereq_uuids = [ref_to_uuid[d] for d in item.get("depends_on", []) if d in ref_to_uuid]
        if item_uuid and prereq_uuids:
            await roadmaps_service.set_prerequisites(
                db, user_id, roadmap.id, item_uuid, Prerequisites(prerequisite_ids=prereq_uuids)
            )

    # Deduplicate resources against caller's existing URLs before inserting/linking.
    resources_raw: list[dict[str, Any]] = list(p.get("resources", []))
    existing_urls: dict[str, Resource] = {}
    if resources_raw:
        rows = (
            await db.execute(select(Resource).where(Resource.user_id == user_id, Resource.url.is_not(None)))
        ).scalars()
        existing_urls = {str(r.url).lower(): r for r in rows if r.url}

    linked_resources = 0
    for res in resources_raw:
        raw_url = res.get("url")
        if not raw_url:
            continue
        existing = existing_urls.get(str(raw_url).lower())
        if existing is not None:
            links = await resources_service.get_resource(db, user_id, existing.id)
            if goal_id not in links.goal_ids:
                await resources_service.set_links(
                    db,
                    user_id,
                    existing.id,
                    LinksUpdate(goal_ids=[*links.goal_ids, goal_id], roadmap_item_ids=links.roadmap_item_ids),
                )
            linked_resources += 1
            continue
        created_res = await resources_service.create_resource(
            db,
            user_id,
            ResourceCreate(
                title=str(res.get("title") or "Course link")[:200],
                url=str(raw_url),
                type=res.get("type") or "website",
                goal_ids=[goal_id],
            ),
        )
        existing_urls[str(raw_url).lower()] = await get_owned(
            db, Resource, created_res.id, user_id, "RESOURCE_NOT_FOUND"
        )
        linked_resources += 1

    proposal.status = "applied"
    proposal.applied_entity_id = roadmap.id
    await db.flush()
    return ProposalConfirmOut(
        proposal_id=proposal.id,
        status=proposal.status,
        entity_type="roadmap",
        entity_id=roadmap.id,
        applied={
            "roadmap_id": str(roadmap.id),
            "goal_id": str(goal_id),
            "title": roadmap.title,
            "description": roadmap.description,
            "created_items": created_items,
            "linked_resources": linked_resources,
        },
    )


async def confirm_reschedule_proposal(db: AsyncSession, user_id: UUID, proposal: AIProposal) -> ProposalConfirmOut:
    """Assistant reschedule proposal delegates strictly to deterministic scheduler (never AI placement)."""
    res = await rescheduling_service.reschedule(db, user_id, reason="manual")
    proposal.status = "applied"
    proposal.applied_entity_id = res.schedule_run_id
    await db.flush()
    return ProposalConfirmOut(
        proposal_id=proposal.id,
        status=proposal.status,
        entity_type="reschedule",
        entity_id=res.schedule_run_id,
        applied={
            "schedule_run_id": str(res.schedule_run_id),
            "planning_version": res.planning_version,
            "blocks_created": res.blocks_created,
            "blocks_updated": res.blocks_updated,
        },
    )


async def run_assistant(
    db: AsyncSession,
    user_id: UUID,
    body: AssistantIn,
    *,
    router: ModelRouter,
) -> AssistantOut:
    started = pytime.perf_counter()
    goal_title: str | None = None
    if body.goal_id is not None:
        goal = await get_owned(db, Goal, body.goal_id, user_id, "GOAL_NOT_FOUND")
        goal_title = goal.title

    await _enforce_daily_budget(db, user_id, interaction_type="assistant")
    injection_flagged = has_injection_signal(body.message)
    input_meta = {"message_chars": len(body.message), "injection_signal": injection_flagged}
    user_msg = build_assistant_user_message(body.message, context_summary=f"Goal: {goal_title}" if goal_title else None)

    try:
        llm = await router.parse_structured(system_prompt=ASSISTANT_SYSTEM_PROMPT, user_data=user_msg, max_tokens=900)
    except ProviderError as exc:
        await _record_interaction(
            db,
            user_id=user_id,
            interaction_type="assistant",
            provider="router",
            model="none",
            input_metadata=input_meta,
            output_data={"error_code": exc.code},
            status="failed",
            started_at=started,
        )
        raise AppError(exc.status_code, exc.code, exc.message) from exc

    try:
        parsed = ModelAssistantOutput.model_validate(json.loads(_strip_json_fence(llm.raw_text)))
        _check_disallowed(
            f"{parsed.answer} {parsed.action.summary or ''} {parsed.action.data.title or ''}",
            message="Assistant response contained disallowed content.",
        )
    except Exception as exc:
        await _record_interaction(
            db,
            user_id=user_id,
            interaction_type="assistant",
            provider=llm.provider,
            model=llm.model,
            input_metadata=input_meta,
            output_data={"error_code": "AI_OUTPUT_INVALID"},
            status="rejected",
            started_at=started,
        )
        if isinstance(exc, AppError):
            raise
        raise AppError(422, "AI_OUTPUT_INVALID", "AI assistant couldn’t produce a structured response.") from exc

    proposal_id: UUID | None = None
    proposal_status: str | None = None
    if parsed.action.type != "none":
        payload_data: dict[str, Any] = {}
        if parsed.action.type in {"goal", "task", "availability", "roadmap_draft"}:
            d = parsed.action.data
            payload_data = {
                "intent": {
                    "type": parsed.action.type,
                    "data": {
                        "title": d.title or parsed.action.summary or "Suggested item",
                        "description": d.description,
                        "priority": d.priority,
                        "preferred_duration_minutes": d.preferred_duration_minutes,
                        "target_window_weeks": d.target_window_weeks,
                        "weekdays": d.weekdays,
                        "start_time": d.start_time,
                        "end_time": d.end_time,
                        "goal_id": str(body.goal_id) if body.goal_id else None,
                    },
                }
            }
        else:
            payload_data = {"goal_id": str(body.goal_id) if body.goal_id else None}

        proposal = AIProposal(
            user_id=user_id,
            proposal_type=parsed.action.type,
            source="assistant",
            status="pending_confirmation",
            confidence=parsed.action.confidence,
            summary=(parsed.action.summary or parsed.answer)[:240],
            payload=payload_data,
            expires_at=datetime.now(UTC) + PROPOSAL_TTL,
        )
        db.add(proposal)
        await db.flush()
        proposal_id = proposal.id
        proposal_status = proposal.status

    await _record_interaction(
        db,
        user_id=user_id,
        interaction_type="assistant",
        provider=llm.provider,
        model=llm.model,
        input_metadata=input_meta,
        output_data={"action_type": parsed.action.type, "proposal_id": str(proposal_id) if proposal_id else None},
        status="succeeded",
        started_at=started,
    )
    return AssistantOut(
        answer=parsed.answer,
        needs_clarification=parsed.needs_clarification,
        clarification_question=parsed.clarification_question,
        proposal_id=proposal_id,
        status=proposal_status,
        action=parsed.action,
    )
