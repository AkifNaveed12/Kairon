import pytest
from pydantic import ValidationError

from app.modules.progress.domain import apply_work_to_effort, completion_rate
from app.modules.tasks.domain import TRANSITIONS, can_transition
from app.modules.tasks.schemas import ChecklistItemCreate, TaskCreate, TaskUpdate


def test_task_lifecycle_transitions() -> None:
    assert can_transition("todo", "in_progress") and can_transition("in_progress", "paused")
    assert can_transition("paused", "completed") and can_transition("completed", "in_progress")
    assert can_transition("archived", "todo")
    assert not can_transition("archived", "completed")
    assert not can_transition("cancelled", "completed")
    assert all(can_transition(s, s) for s in TRANSITIONS)
    assert all(can_transition(s, "archived") for s in TRANSITIONS)


def test_task_validation() -> None:
    created = TaskCreate(title="  Implement BST delete  ")
    assert created.title == "Implement BST delete"
    assert created.original_estimate_minutes == 45
    for bad in (
        {"title": "   "},
        {"title": "x" * 201},
        {"title": "a", "original_estimate_minutes": 0},
        {"title": "a", "priority": "urgent"},
        {"title": "a", "energy": "extreme"},
        {"title": "a", "user_id": "00000000-0000-0000-0000-000000000000"},
    ):
        with pytest.raises(ValidationError):
            TaskCreate.model_validate(bad)
    for bad_upd in ({"version": 0}, {"remaining_minutes": -1}):
        with pytest.raises(ValidationError):
            TaskUpdate.model_validate(bad_upd)
    with pytest.raises(ValidationError):
        ChecklistItemCreate.model_validate({"title": " ", "position": -1})


def test_effort_model_math() -> None:
    assert apply_work_to_effort(120, 120, 0, 45) == (75, 45, "partial")
    assert apply_work_to_effort(120, 75, 45, 90) == (0, 135, "completed")
    assert apply_work_to_effort(90, 90, 0, 20, mark_completed=True) == (0, 20, "completed")
    assert (completion_rate(60, 45), completion_rate(0, 0), completion_rate(0, 15)) == (0.75, 0.0, 1.0)
