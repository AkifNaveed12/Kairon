"""Unit tests for dynamic rescheduling domain logic (horizon, reconciliation, explanations)."""

from datetime import UTC, datetime, timedelta
from uuid import uuid4
from zoneinfo import ZoneInfo

from app.modules.rescheduling.domain import (
    BlockSnapshot,
    compute_affected_horizon,
    format_change_reason,
    reconcile_placements,
)
from app.modules.scheduling.engine.types import PlannedPlacement

KARACHI = ZoneInfo("Asia/Karachi")


def test_compute_affected_horizon_scopes_future_and_deadlines() -> None:
    now = datetime(2026, 12, 7, 10, 2, tzinfo=UTC)  # 15:02 Karachi
    pivot = datetime(2026, 12, 8, 13, 0, tzinfo=UTC)  # Tue 18:00 Karachi
    late_deadline = datetime(2026, 12, 18, 12, 0, tzinfo=UTC)

    # Missed session starts at max(rounded now, pivot) and reaches past deadline day.
    s_miss, e_miss = compute_affected_horizon(
        "missed_session",
        KARACHI,
        now,
        pivot_at=pivot,
        deadlines=[late_deadline],
    )
    assert s_miss == pivot
    assert e_miss > late_deadline

    # Calendar change uses local midnight of the event day when event is in future.
    s_cal, _ = compute_affected_horizon("calendar_changed", KARACHI, now, pivot_at=pivot)
    assert s_cal.astimezone(KARACHI).hour == 0
    assert s_cal >= now

    # Horizon never exceeds 31 days even if deadline is months away.
    far_deadline = now + timedelta(days=90)
    s_cap, e_cap = compute_affected_horizon("deadline_changed", KARACHI, now, deadlines=[far_deadline])
    assert e_cap - s_cap <= timedelta(days=31)


def test_reconcile_placements_distinguishes_unchanged_moved_resized_created_removed() -> None:
    t1, t2, t3 = uuid4(), uuid4(), uuid4()
    b_keep = uuid4()
    b_move = uuid4()
    b_resize = uuid4()
    b_remove = uuid4()
    base = datetime(2026, 12, 7, 13, 0, tzinfo=UTC)  # Mon 18:00 Karachi

    old_blocks = [
        BlockSnapshot(b_keep, t1, "Keep me", base, base + timedelta(minutes=60)),
        BlockSnapshot(b_move, t1, "Move me", base + timedelta(hours=1), base + timedelta(hours=2)),
        BlockSnapshot(b_resize, t2, "Shrink me", base + timedelta(days=1), base + timedelta(days=1, minutes=60)),
        BlockSnapshot(b_remove, t3, "Done early", base + timedelta(days=2), base + timedelta(days=2, minutes=45)),
    ]
    new_placements = [
        PlannedPlacement(t1, "Keep me", base, base + timedelta(minutes=60), "kept"),
        PlannedPlacement(t1, "Move me", base + timedelta(hours=3), base + timedelta(hours=4), "moved"),
        PlannedPlacement(t2, "Shrink me", base + timedelta(days=1), base + timedelta(days=1, minutes=30), "resized"),
        PlannedPlacement(t2, "New extra", base + timedelta(days=3), base + timedelta(days=3, minutes=45), "created"),
    ]

    result = reconcile_placements(old_blocks, new_placements, trigger_label="calendar update", tz=KARACHI)
    assert [b.id for b, _ in result.unchanged] == [b_keep]
    assert {(b.id, d.action) for b, _, d in result.updated} == {(b_move, "moved"), (b_resize, "resized")}
    assert [b.id for b, _ in result.removed] == [b_remove]
    assert len(result.created) == 1 and result.created[0].title == "New extra"

    move_draft = next(d for b, _, d in result.updated if b.id == b_move)
    assert move_draft.before_start_at == base + timedelta(hours=1)
    assert move_draft.after_start_at == base + timedelta(hours=3)
    assert "calendar update" in move_draft.reason


def test_format_change_reason_caps_length_to_500() -> None:
    now = datetime(2026, 12, 7, 13, 0, tzinfo=UTC)
    text = format_change_reason(
        "moved",
        "X" * 600,
        before_start=now,
        before_end=now + timedelta(hours=1),
        after_start=now + timedelta(hours=2),
        after_end=now + timedelta(hours=3),
        trigger_label="missed session",
        tz=KARACHI,
    )
    assert 1 <= len(text) <= 500
