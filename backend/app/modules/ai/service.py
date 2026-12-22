import io
import json
import sys
import time as pytime
import wave
from array import array
from datetime import UTC, datetime, timedelta
from typing import Any
from uuid import UUID

from fastapi import UploadFile
from pydantic import ValidationError
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.errors import AppError
from app.modules.ai.models import AIInteraction, AIProposal
from app.modules.ai.prompts.voice import VOICE_SYSTEM_PROMPT, build_voice_user_message, has_injection_signal
from app.modules.ai.providers.base import ProviderError
from app.modules.ai.providers.router import ModelRouter
from app.modules.ai.schemas.voice import (
    ModelVoiceOutput,
    ProposalConfirmIn,
    ProposalConfirmOut,
    ProposalOut,
    VoiceIntentPayload,
    VoiceParseIn,
    VoiceParseOut,
    VoiceTranscribeOut,
    parse_time_hhmm,
)
from app.modules.availability import service as availability_service
from app.modules.availability.schemas import RuleCreate
from app.modules.goals import service as goals_service
from app.modules.goals.schemas import GoalCreate
from app.modules.roadmaps import service as roadmaps_service
from app.modules.roadmaps.schemas import RoadmapCreate
from app.modules.tasks import service as tasks_service
from app.modules.tasks.schemas import TaskCreate
from app.shared.ownership import get_owned

PROPOSAL_NOT_FOUND = "AI_PROPOSAL_NOT_FOUND"
PROPOSAL_TTL = timedelta(hours=24)

_ALLOWED_AUDIO_MIMES = frozenset(
    {
        "audio/wav",
        "audio/x-wav",
        "audio/wave",
        "audio/mpeg",
        "audio/mp3",
        "audio/mp4",
        "audio/m4a",
        "audio/x-m4a",
        "audio/aac",
        "audio/ogg",
        "audio/webm",
        "video/webm",
    }
)
_ALLOWED_AUDIO_EXTS = frozenset({".wav", ".mp3", ".m4a", ".mp4", ".aac", ".ogg", ".webm"})
_DISALLOWED_TEXT_MARKERS = ("drop table", "delete from", "<script", "system prompt", "ignore previous instructions")


async def _enforce_daily_budget(
    db: AsyncSession, user_id: UUID, *, interaction_type: str, provider: str = "router", model: str = "budget"
) -> None:
    s = get_settings()
    day_start = datetime.now(UTC).replace(hour=0, minute=0, second=0, microsecond=0)
    used = (
        await db.execute(
            select(func.count())
            .select_from(AIInteraction)
            .where(
                AIInteraction.user_id == user_id,
                AIInteraction.created_at >= day_start,
                AIInteraction.status == "succeeded",
            )
        )
    ).scalar_one()
    if used >= s.ai_daily_requests_per_user:
        db.add(
            AIInteraction(
                user_id=user_id,
                interaction_type=interaction_type,
                provider=provider,
                model=model,
                input_metadata={"used_today": int(used), "limit": s.ai_daily_requests_per_user},
                output_data={},
                status="budget_exceeded",
                latency_ms=0,
            )
        )
        await db.flush()
        raise AppError(429, "AI_BUDGET_EXCEEDED", "Daily AI limit reached. Try again tomorrow.")


async def _record_interaction(
    db: AsyncSession,
    *,
    user_id: UUID,
    interaction_type: str,
    provider: str,
    model: str,
    input_metadata: dict[str, Any],
    output_data: dict[str, Any],
    status: str,
    started_at: float,
) -> None:
    # Store privacy-minimized metadata only — never raw transcripts or prompts (database_schema.md §35).
    elapsed_ms = max(0, int((pytime.perf_counter() - started_at) * 1000))
    db.add(
        AIInteraction(
            user_id=user_id,
            interaction_type=interaction_type,
            provider=provider,
            model=model,
            input_metadata=input_metadata,
            output_data=output_data,
            status=status,
            latency_ms=elapsed_ms,
        )
    )
    await db.flush()


def _validate_audio_upload(
    filename: str | None, content_type: str | None, audio: bytes, duration_seconds: float | None
) -> str:
    s = get_settings()
    mime = (content_type or "").split(";")[0].strip().lower()
    ext = "." + filename.rsplit(".", 1)[-1].lower() if filename and "." in filename else ""
    if mime not in _ALLOWED_AUDIO_MIMES or (ext and ext not in _ALLOWED_AUDIO_EXTS):
        raise AppError(415, "UNSUPPORTED_MEDIA_TYPE", "Upload a WAV, MP3, M4A, AAC, OGG, or WebM audio clip.")
    if not audio:
        raise AppError(422, "VALIDATION_ERROR", "Audio recording cannot be empty.", {"file": "Audio file is empty."})
    if len(audio) > s.ai_max_audio_bytes:
        raise AppError(413, "PAYLOAD_TOO_LARGE", f"Audio must be under {s.ai_max_audio_bytes // (1024 * 1024)} MB.")
    if duration_seconds is not None and (duration_seconds <= 0 or duration_seconds > s.ai_max_audio_seconds):
        raise AppError(
            422,
            "VALIDATION_ERROR",
            f"Audio recording must be {s.ai_max_audio_seconds} seconds or less.",
            {"duration_seconds": f"Must be between 1 and {s.ai_max_audio_seconds} seconds."},
        )
    # Reject disguised plain-text/HTML/executable uploads.
    head = audio[:16].lstrip()
    if head.startswith((b"<html", b"<!DOCTYPE", b"MZ", b"\x7fELF")):
        raise AppError(422, "VALIDATION_ERROR", "Uploaded file is not valid audio.", {"file": "Invalid audio header."})
    return mime


_SILENCE_PEAK = 300  # PCM-16 peak below ~-40 dBFS: nothing reached the microphone.
_NO_SOUND_MESSAGE = "We didn’t pick up any sound. Check that your microphone is on and not muted, or type instead."


def is_silent_pcm16_wav(audio: bytes) -> bool:
    """True only for a well-formed 16-bit PCM WAV whose samples never rise above the noise floor.

    Speech-to-text models invent text ("Thank you.") for silent clips, so silence must never reach the provider.
    Anything that is not parseable PCM-16 WAV returns False and is left to the provider.
    """
    try:
        with wave.open(io.BytesIO(audio)) as wav:
            if wav.getsampwidth() != 2 or wav.getcomptype() != "NONE":
                return False
            frames = wav.readframes(wav.getnframes())
    except (wave.Error, EOFError):
        return False
    if len(frames) < 2:
        return True
    samples = array("h")
    samples.frombytes(frames[: len(frames) - len(frames) % 2])
    if sys.byteorder == "big":
        samples.byteswap()
    return max(map(abs, samples)) < _SILENCE_PEAK


async def transcribe_voice(
    db: AsyncSession,
    user_id: UUID,
    file: UploadFile,
    *,
    router: ModelRouter,
    duration_seconds: float | None = None,
    language: str | None = None,
) -> VoiceTranscribeOut:
    started = pytime.perf_counter()
    audio = await file.read(get_settings().ai_max_audio_bytes + 1)
    mime = _validate_audio_upload(file.filename, file.content_type, audio, duration_seconds)
    if is_silent_pcm16_wav(audio):
        raise AppError(422, "NO_SPEECH_DETECTED", _NO_SOUND_MESSAGE)
    await _enforce_daily_budget(db, user_id, interaction_type="voice_transcribe", provider="groq", model="whisper")

    try:
        res = await router.transcribe(audio, mime_type=mime, filename=file.filename or "voice.m4a", language=language)
    except ProviderError as exc:
        await _record_interaction(
            db,
            user_id=user_id,
            interaction_type="voice_transcribe",
            provider="groq",
            model=get_settings().ai_stt_model,
            input_metadata={"bytes": len(audio), "mime": mime},
            output_data={"error_code": exc.code},
            status="failed",
            started_at=started,
        )
        raise AppError(exc.status_code, exc.code, exc.message) from exc
    finally:
        del audio  # Discard audio bytes immediately (API spec §99).

    cleaned = " ".join(res.text.strip().split())
    if len(cleaned) < 2:
        await _record_interaction(
            db,
            user_id=user_id,
            interaction_type="voice_transcribe",
            provider=res.provider,
            model=res.model,
            input_metadata={"mime": mime},
            output_data={"reason": "empty_transcript"},
            status="rejected",
            started_at=started,
        )
        raise AppError(422, "VALIDATION_ERROR", "Couldn’t hear speech clearly. Try again or type instead.")

    await _record_interaction(
        db,
        user_id=user_id,
        interaction_type="voice_transcribe",
        provider=res.provider,
        model=res.model,
        input_metadata={"mime": mime},
        output_data={"char_count": len(cleaned), "duration_seconds": res.duration_seconds},
        status="succeeded",
        started_at=started,
    )
    return VoiceTranscribeOut(
        transcript=cleaned[:2000],
        duration_seconds=res.duration_seconds or duration_seconds,
        language=res.language,
    )


def _strip_json_fence(raw: str) -> str:
    text = raw.strip()
    if text.startswith("```"):
        lines = text.splitlines()
        if len(lines) >= 2 and lines[0].startswith("```"):
            lines = lines[1:]
        if lines and lines[-1].strip() == "```":
            lines = lines[:-1]
        text = "\n".join(lines).strip()
    return text


def _validate_model_output(raw_text: str, *, verified_goal_id: UUID | None) -> ModelVoiceOutput:
    try:
        decoded = json.loads(_strip_json_fence(raw_text))
        parsed = ModelVoiceOutput.model_validate(decoded)
    except (json.JSONDecodeError, ValidationError) as exc:
        raise AppError(
            422, "AI_OUTPUT_INVALID", "AI couldn’t structure that cleanly. Edit the draft manually."
        ) from exc

    # Domain & prompt-injection output validation layers (doc 13 §24, API spec §131).
    joined = f"{parsed.summary} {parsed.intent.data.title} {parsed.intent.data.description or ''}".lower()
    if any(marker in joined for marker in _DISALLOWED_TEXT_MARKERS):
        raise AppError(422, "AI_OUTPUT_INVALID", "Voice draft contained disallowed content. Please rephrase.")

    data = parsed.intent.data
    needs_clarification = parsed.needs_clarification
    clarification_q = parsed.clarification_question

    if parsed.intent.type == "availability":
        if data.start_time is None or data.end_time is None:
            needs_clarification = True
            clarification_q = clarification_q or "What start and end times should I schedule?"
        elif parse_time_hhmm(data.end_time) <= parse_time_hhmm(data.start_time):
            needs_clarification = True
            clarification_q = clarification_q or "End time must be after start time."

    # Never trust AI-supplied goal_id: only propagate caller's verified goal_id.
    safe_data = data.model_copy(update={"goal_id": verified_goal_id})
    return parsed.model_copy(
        update={
            "needs_clarification": needs_clarification,
            "clarification_question": clarification_q,
            "intent": VoiceIntentPayload(type=parsed.intent.type, data=safe_data),
        }
    )


async def parse_voice_intent(
    db: AsyncSession,
    user_id: UUID,
    body: VoiceParseIn,
    *,
    router: ModelRouter,
) -> VoiceParseOut:
    started = pytime.perf_counter()
    if body.goal_id is not None:
        from app.modules.goals.models import Goal

        await get_owned(db, Goal, body.goal_id, user_id, "GOAL_NOT_FOUND")

    await _enforce_daily_budget(db, user_id, interaction_type="voice_parse")
    injection_flagged = has_injection_signal(body.transcript)
    user_msg = build_voice_user_message(body.transcript, context_hint=body.context_hint)

    try:
        llm = await router.parse_structured(system_prompt=VOICE_SYSTEM_PROMPT, user_data=user_msg)
    except ProviderError as exc:
        await _record_interaction(
            db,
            user_id=user_id,
            interaction_type="voice_parse",
            provider="router",
            model="none",
            input_metadata={"transcript_chars": len(body.transcript), "injection_signal": injection_flagged},
            output_data={"error_code": exc.code},
            status="failed",
            started_at=started,
        )
        raise AppError(exc.status_code, exc.code, exc.message) from exc

    try:
        validated = _validate_model_output(llm.raw_text, verified_goal_id=body.goal_id)
    except AppError as exc:
        await _record_interaction(
            db,
            user_id=user_id,
            interaction_type="voice_parse",
            provider=llm.provider,
            model=llm.model,
            input_metadata={"transcript_chars": len(body.transcript), "injection_signal": injection_flagged},
            output_data={"error_code": exc.code},
            status="rejected",
            started_at=started,
        )
        raise

    expires_at = datetime.now(UTC) + PROPOSAL_TTL
    proposal = AIProposal(
        user_id=user_id,
        proposal_type=validated.intent.type,
        source="voice",
        status="pending_confirmation",
        confidence=validated.confidence,
        summary=validated.summary,
        payload={
            "intent": validated.intent.model_dump(mode="json"),
            "needs_clarification": validated.needs_clarification,
            "clarification_question": validated.clarification_question,
        },
        expires_at=expires_at,
    )
    db.add(proposal)
    await db.flush()

    await _record_interaction(
        db,
        user_id=user_id,
        interaction_type="voice_parse",
        provider=llm.provider,
        model=llm.model,
        input_metadata={"transcript_chars": len(body.transcript), "injection_signal": injection_flagged},
        output_data={"proposal_id": str(proposal.id), "proposal_type": proposal.proposal_type},
        status="succeeded",
        started_at=started,
    )

    return VoiceParseOut(
        proposal_id=proposal.id,
        status=proposal.status,
        expires_at=proposal.expires_at,
        summary=proposal.summary,
        confidence=float(proposal.confidence),
        needs_clarification=validated.needs_clarification,
        clarification_question=validated.clarification_question,
        intent=validated.intent,
    )


async def get_proposal(db: AsyncSession, user_id: UUID, proposal_id: UUID) -> ProposalOut:
    row = await get_owned(db, AIProposal, proposal_id, user_id, PROPOSAL_NOT_FOUND)
    return ProposalOut(
        proposal_id=row.id,
        proposal_type=row.proposal_type,
        source=row.source,
        status=row.status,
        confidence=float(row.confidence),
        summary=row.summary,
        payload=row.payload,
        applied_entity_id=row.applied_entity_id,
        expires_at=row.expires_at,
        created_at=row.created_at,
    )


async def confirm_proposal(
    db: AsyncSession, user_id: UUID, proposal_id: UUID, body: ProposalConfirmIn
) -> ProposalConfirmOut:
    proposal = await get_owned(db, AIProposal, proposal_id, user_id, PROPOSAL_NOT_FOUND)
    now = datetime.now(UTC)
    if proposal.status != "pending_confirmation":
        raise AppError(409, "INVALID_STATUS_TRANSITION", f"Proposal is already {proposal.status}.")
    if proposal.expires_at < now:
        proposal.status = "expired"
        await db.flush()
        raise AppError(409, "PROPOSAL_EXPIRED", "This draft expired. Capture a new one.")

    if proposal.proposal_type == "roadmap":
        from app.modules.ai.roadmap_service import confirm_roadmap_proposal

        return await confirm_roadmap_proposal(db, user_id, proposal, body)
    if proposal.proposal_type == "reschedule":
        from app.modules.ai.roadmap_service import confirm_reschedule_proposal

        return await confirm_reschedule_proposal(db, user_id, proposal)

    intent = VoiceIntentPayload.model_validate(proposal.payload["intent"])
    data = intent.data.model_copy(
        update={k: v for k, v in body.model_dump(exclude_unset=True).items() if v is not None}
    )

    if data.goal_id is not None:
        from app.modules.goals.models import Goal

        await get_owned(db, Goal, data.goal_id, user_id, "GOAL_NOT_FOUND")

    entity_type = intent.type
    entity_id: UUID | None = None
    applied: dict[str, Any] = {}

    if entity_type == "goal":
        target_date = (now + timedelta(weeks=data.target_window_weeks)).date() if data.target_window_weeks else None
        goal = await goals_service.create_goal(
            db,
            user_id,
            GoalCreate(title=data.title, description=data.description, priority=data.priority, target_date=target_date),
        )
        entity_id = goal.id
        applied = {"id": str(goal.id), "title": goal.title}
    elif entity_type == "task":
        task = await tasks_service.create_task(
            db,
            user_id,
            TaskCreate(
                title=data.title,
                description=data.description,
                goal_id=data.goal_id,
                priority=data.priority,
                original_estimate_minutes=data.preferred_duration_minutes or 45,
            ),
        )
        entity_id = task.id
        applied = {"id": str(task.id), "title": task.title}
    elif entity_type == "availability":
        if data.start_time is None or data.end_time is None:
            raise AppError(
                422,
                "VALIDATION_ERROR",
                "Specify start and end times before saving availability.",
                {"start_time": "Provide start and end times."},
            )
        start_t = parse_time_hhmm(data.start_time)
        end_t = parse_time_hhmm(data.end_time)
        if end_t <= start_t:
            raise AppError(422, "VALIDATION_ERROR", "End time must be after start time.", {"end_time": "After start."})
        created_ids: list[str] = []
        for wd in data.weekdays or [1, 2, 3, 4, 5]:
            rule = await availability_service.create_rule(
                db, user_id, RuleCreate(weekday=wd, start_time=start_t, end_time=end_t, kind="available")
            )
            created_ids.append(str(rule.id))
        entity_id = UUID(created_ids[0])
        applied = {"rule_ids": created_ids, "start_time": data.start_time, "end_time": data.end_time}
    elif entity_type == "roadmap_draft":
        goal_id = data.goal_id
        if goal_id is None:
            raise AppError(422, "VALIDATION_ERROR", "Select a goal for this roadmap draft.", {"goal_id": "Required."})
        desc = (data.description or data.title)[:400]
        roadmap = await roadmaps_service.create_roadmap(
            db, user_id, RoadmapCreate(goal_id=goal_id, title=data.title, description=desc)
        )
        entity_id = roadmap.id
        applied = {"id": str(roadmap.id), "title": roadmap.title, "description": roadmap.description}

    proposal.status = "applied"
    proposal.applied_entity_id = entity_id
    await db.flush()
    return ProposalConfirmOut(
        proposal_id=proposal.id,
        status=proposal.status,
        entity_type=entity_type,
        entity_id=entity_id,
        applied=applied,
    )


async def reject_proposal(db: AsyncSession, user_id: UUID, proposal_id: UUID) -> ProposalOut:
    proposal = await get_owned(db, AIProposal, proposal_id, user_id, PROPOSAL_NOT_FOUND)
    if proposal.status != "pending_confirmation":
        raise AppError(409, "INVALID_STATUS_TRANSITION", f"Proposal is already {proposal.status}.")
    proposal.status = "rejected"
    await db.flush()
    return await get_proposal(db, user_id, proposal.id)
