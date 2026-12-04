from datetime import UTC, datetime, timedelta
from uuid import uuid4

import pytest
from pydantic import ValidationError

from app.modules.focus_sessions.domain import elapsed_minutes, elapsed_seconds, pause_duration_seconds
from app.modules.focus_sessions.schemas import FocusFinish, FocusStart


def test_elapsed_accounts_for_pauses_and_clock_skew() -> None:
    start = datetime(2026, 12, 4, 10, 0, tzinfo=UTC)
    now = start + timedelta(minutes=30)
    assert elapsed_seconds(start, 300, None, now) == 1500
    assert elapsed_minutes(start, 300, None, now) == 25

    # Currently paused: ignores time since `paused_at`.
    paused_at = start + timedelta(minutes=12)
    assert elapsed_minutes(start, 120, paused_at, now) == 10
    assert pause_duration_seconds(paused_at, now) == 18 * 60

    # Negative delta never goes below zero.
    assert elapsed_seconds(start, 5000, None, now) == 0


def test_focus_schema_validation() -> None:
    tid = str(uuid4())
    assert FocusStart(task_id=uuid4(), planned_minutes=45).planned_minutes == 45
    for bad in (
        {"task_id": tid, "planned_minutes": 0},
        {"task_id": tid, "planned_minutes": 601},
        {"task_id": tid, "user_id": tid},
    ):
        with pytest.raises(ValidationError):
            FocusStart.model_validate(bad)
    with pytest.raises(ValidationError):
        FocusFinish(actual_minutes=-5)
