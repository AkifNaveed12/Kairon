"""Unit tests for Phase 21 bounded personalization signals, outliers, recency & scheduler soft bias."""

from datetime import UTC, datetime, timedelta
from uuid import uuid4
from zoneinfo import ZoneInfo

from app.modules.availability.domain import Rule, free_windows
from app.modules.personalization.domain import (
    SessionObservation,
    compute_personalization,
    personalization_slot_bonus,
)
from app.modules.profile.preferences import PlanningPreferences
from app.modules.scheduling.engine.allocator import schedule
from app.modules.scheduling.engine.types import PlanningContext, TaskCandidate


def test_insufficient_evidence_and_outliers_produce_no_signals() -> None:
    now = datetime(2026, 12, 5, 12, 0, tzinfo=UTC)
    tz = ZoneInfo("UTC")
    prefs = PlanningPreferences()
    obs = [
        # Abnormal 12h forgotten timer + 1m accidental tap must be filtered out.
        SessionObservation(now - timedelta(days=1), 45, 720, "completed"),
        SessionObservation(now - timedelta(days=1), 45, 1, "completed"),
        # Older than 90d ignored.
        SessionObservation(now - timedelta(days=100), 45, 45, "completed"),
        # Only 3 valid samples (< MIN_EVIDENCE_SESSIONS = 5).
        SessionObservation(now - timedelta(days=1), 45, 30, "completed"),
        SessionObservation(now - timedelta(days=2), 45, 30, "completed"),
        SessionObservation(now - timedelta(days=3), 45, 30, "completed"),
    ]
    res = compute_personalization(obs, prefs, tz, now)
    assert res.sample_count == 3
    assert res.signals == []
    assert res.proposals == []
    assert res.preferred_window is None


def test_recency_weighted_signals_and_deterministic_proposals() -> None:
    now = datetime(2026, 12, 5, 18, 0, tzinfo=UTC)
    tz = ZoneInfo("Asia/Karachi")
    prefs = PlanningPreferences(preferred_session_minutes=60, normal_day_minutes=180)
    # 6 recent evening sessions in Karachi (19:00 local = 14:00 UTC) finishing in ~30m.
    obs = [
        SessionObservation(
            datetime(2026, 12, 4, 14, 0, tzinfo=UTC) - timedelta(days=i),
            planned_minutes=60,
            actual_minutes=30,
            status="completed",
        )
        for i in range(6)
    ]
    # Plus 2 stale 60m sessions 45 days ago -> outweighed by 2x recency on recent 30m work.
    obs.extend(
        [
            SessionObservation(now - timedelta(days=45), planned_minutes=60, actual_minutes=60, status="completed"),
            SessionObservation(now - timedelta(days=46), planned_minutes=60, actual_minutes=60, status="completed"),
        ]
    )

    res1 = compute_personalization(obs, prefs, tz, now)
    res2 = compute_personalization(obs, prefs, tz, now)
    assert res1 == res2  # deterministic
    assert res1.preferred_window == "evening"
    assert res1.window_confidence == "medium"
    assert res1.effective_session_minutes is not None and res1.effective_session_minutes <= 40
    assert any(p.category == "session_length" for p in res1.proposals)


def test_soft_bonus_respects_opt_out_and_never_overrides_priority_or_hard_bounds() -> None:
    tz = ZoneInfo("UTC")
    morning = datetime(2026, 12, 7, 9, 0, tzinfo=UTC)
    evening = datetime(2026, 12, 7, 19, 0, tzinfo=UTC)

    assert (
        personalization_slot_bonus(evening, tz, enabled=False, preferred_window="evening", window_confidence="high")
        == 0.0
    )
    assert (
        personalization_slot_bonus(evening, tz, enabled=True, preferred_window="evening", window_confidence="low")
        == 0.0
    )
    assert (
        personalization_slot_bonus(evening, tz, enabled=True, preferred_window="evening", window_confidence="high")
        == 18.0
    )

    # Hard constraint invariance: morning-only availability still schedules even when user prefers evening.
    windows = free_windows(
        [Rule(1, morning.time(), (morning + timedelta(hours=2)).time(), "available")],
        [],
        tz,
        morning.date(),
        morning.date(),
    )
    ctx = PlanningContext(
        user_id=uuid4(),
        timezone=tz,
        window_start=morning,
        window_end=morning + timedelta(hours=2),
        now=morning,
        free_windows=windows,
        fixed_occurrences=[],
        locked_blocks=[],
        tasks=[TaskCandidate(uuid4(), "Hard Window Task", None, None, "high", 60)],
        preferences=PlanningPreferences(),
        personalization_enabled=True,
        personalization_window="evening",
        personalization_confidence="high",
    )
    out = schedule(ctx)
    assert len(out.placements) == 1
    assert out.placements[0].start_at == morning
