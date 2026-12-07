"""Audit unit tests for Phases 7-15 backend validation, edge cases, and security guards."""

from datetime import UTC, datetime, time, timedelta
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest

from app.core.config import get_settings
from app.core.errors import AppError
from app.core.rate_limit import check_rate
from app.modules.ai.prompts.voice import build_voice_user_message
from app.modules.ai.roadmap_service import validate_roadmap_output
from app.modules.files.service import assert_safe_filename, validate_timetable_upload
from app.modules.integrations.providers.google_calendar.adapter import normalize_google_event
from app.modules.integrations.security import verify_oauth_state
from app.modules.profile.preferences import PlanningPreferences, validate_preferences
from app.modules.progress.domain import apply_work_to_effort
from app.modules.rescheduling.domain import MAX_HORIZON, compute_affected_horizon, round_up_5m


def test_phase7_effort_math_clamps_overshoot_and_zero_inputs() -> None:
    # Working longer than original estimate clamps remaining to 0 and completes cleanly.
    remaining, actual, status = apply_work_to_effort(45, 30, 15, 60)
    assert (remaining, actual, status) == (0, 75, "completed")

    # Partial zero-minute work keeps remaining intact.
    remaining2, actual2, status2 = apply_work_to_effort(60, 60, 0, 0)
    assert (remaining2, actual2, status2) == (60, 0, "partial")


def test_phase9_rescheduling_horizon_clamps_past_start_and_max_horizon() -> None:
    tz = ZoneInfo("UTC")
    now = datetime(2026, 12, 7, 10, 2, tzinfo=UTC)
    assert round_up_5m(now) == datetime(2026, 12, 7, 10, 5, tzinfo=UTC)

    # Past requested_start floors at rounded now; distant deadline clamps to MAX_HORIZON (31d).
    start, end = compute_affected_horizon(
        "missed_session",
        tz,
        now,
        requested_start=now - timedelta(hours=3),
        deadlines=[now + timedelta(days=90)],
    )
    assert start == datetime(2026, 12, 7, 10, 5, tzinfo=UTC)
    assert end == start + MAX_HORIZON


def test_phase10_preferences_reject_work_cutoff_inside_overnight_sleep() -> None:
    prefs = PlanningPreferences(
        day_mode="normal",
        minimum_day_minutes=60,
        normal_day_minutes=180,
        deep_work_day_minutes=300,
        preferred_session_minutes=60,
        break_minutes=10,
        latest_work_time="01:30",
        sleep_start="23:00",
        sleep_end="07:00",
    )
    errors = validate_preferences(prefs)
    assert errors
    assert any("sleep" in k or "work" in k or "sleep" in v.lower() for k, v in errors.items())


def test_phase12_voice_context_hint_normalizes_unknown_roadmap_draft() -> None:
    # Documents mismatch where mobile sends 'roadmap_draft' and backend falls back to 'auto'.
    msg = build_voice_user_message("Build me a DSA plan", context_hint="roadmap_draft")
    assert "Context hint (trusted app UI): auto" in msg


def test_phase13_timetable_upload_rejects_traversal_bad_magic_and_active_pdf_scripts() -> None:
    with pytest.raises(AppError) as trav:
        assert_safe_filename("../../etc/passwd.png")
    assert trav.value.status == 422

    with pytest.raises(AppError) as nul:
        assert_safe_filename("schedule.png\x00.exe")
    assert nul.value.status == 422

    with pytest.raises(AppError) as empty:
        validate_timetable_upload("empty.png", "image/png", b"")
    assert empty.value.status == 422

    # Valid PNG header + IHDR claiming 20,000x20,000 decompression bomb is rejected.
    huge_png = b"\x89PNG\r\n\x1a\n" + b"\x00\x00\x00\rIHDR" + (20_000).to_bytes(4, "big") + (20_000).to_bytes(4, "big")
    with pytest.raises(AppError) as dim:
        validate_timetable_upload("bomb.png", "image/png", huge_png + b"\x00" * 16)
    assert dim.value.status == 422

    # PDF containing /JavaScript action is blocked.
    evil_pdf = b"%PDF-1.7\n1 0 obj << /JavaScript (app.alert(1)) >> endobj"
    with pytest.raises(AppError) as pdf_js:
        validate_timetable_upload("evil.pdf", "application/pdf", evil_pdf)
    assert pdf_js.value.status == 422


def test_phase14_roadmap_validator_rejects_cycles_and_malformed_json() -> None:
    gid = uuid4()
    with pytest.raises(AppError) as bad_json:
        validate_roadmap_output("not json", verified_goal_id=gid, goal_title="Goal", source_url=None)
    assert bad_json.value.status == 422 and bad_json.value.code == "AI_OUTPUT_INVALID"

    cyclic = (
        '{"summary":"Loop","confidence":0.9,"needs_clarification":false,"roadmap":{'
        '"title":"Cycle","description":"bad","items":['
        '{"ref":"a","parent_ref":"b","title":"Step A","estimated_minutes":60},'
        '{"ref":"b","parent_ref":"a","title":"Step B","estimated_minutes":60}'
        '],"resources":[]}}'
    )
    with pytest.raises(AppError) as cyc_err:
        validate_roadmap_output(cyclic, verified_goal_id=gid, goal_title="Goal", source_url=None)
    assert cyc_err.value.status == 422


def test_phase15_google_event_normalization_and_state_tamper_edges() -> None:
    # Cancelled events and malformed OAuth states are handled safely.
    cancelled = normalize_google_event(
        {"id": "ev1", "status": "cancelled", "start": {"date": "2026-12-07"}, "end": {"date": "2026-12-08"}},
        "UTC",
    )
    assert cancelled is not None and cancelled.is_cancelled is True

    all_day = normalize_google_event(
        {
            "id": "ev2",
            "status": "confirmed",
            "summary": "   ",
            "start": {"date": "2026-12-07"},
            "end": {"date": "2026-12-08"},
        },
        "UTC",
    )
    assert all_day is not None
    assert len(all_day.title) > 0
    assert (all_day.end_at - all_day.start_at).total_seconds() == 24 * 3600
    assert all_day.start_at.time() == time(0, 0)

    with pytest.raises(AppError) as bad_state:
        verify_oauth_state("invalid-state-token", "google_calendar")
    assert bad_state.value.status == 400 and bad_state.value.code == "INVALID_OAUTH_STATE"


def test_security_fixed_window_rate_limiter_blocks_burst_with_429() -> None:
    limit = get_settings().rate_limits["writes"]
    key = f"audit-burst-{uuid4()}"
    for _ in range(limit):
        check_rate("writes", key, now=1_000.0)
    with pytest.raises(AppError) as limited_exc:
        check_rate("writes", key, now=1_000.0)
    assert limited_exc.value.status == 429 and limited_exc.value.code == "RATE_LIMITED"
    assert int(limited_exc.value.headers["Retry-After"]) >= 1
