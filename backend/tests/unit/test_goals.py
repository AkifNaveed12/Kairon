import pytest
from pydantic import ValidationError

from app.modules.goals.domain import TRANSITIONS, can_transition
from app.modules.goals.schemas import GoalCreate, GoalUpdate


def test_lifecycle_transitions() -> None:
    assert can_transition("active", "paused") and can_transition("paused", "active")
    assert can_transition("completed", "active")  # reopen
    assert can_transition("archived", "active")  # restore
    assert not can_transition("paused", "completed")
    assert not can_transition("archived", "completed")
    assert not can_transition("planned", "completed")
    assert all(can_transition(s, s) for s in TRANSITIONS)
    assert all(can_transition(s, "archived") for s in TRANSITIONS)


def test_goal_validation() -> None:
    assert GoalCreate(title="  Learn Rust ").title == "Learn Rust"
    for bad in ({"title": "   "}, {"title": "x" * 201}, {"title": "a", "priority": "urgent"},
                {"title": "a", "category": "dating"}, {"title": "a", "status": "archived"},
                {"title": "a", "user_id": "00000000-0000-0000-0000-000000000000"}):  # fmt: skip
        with pytest.raises(ValidationError):
            GoalCreate.model_validate(bad)
    with pytest.raises(ValidationError):
        GoalUpdate(version=0)
