"""Task lifecycle & dependency rules (planning.md §22, API_SPECIFICATION.md §55–63)."""

TRANSITIONS: dict[str, frozenset[str]] = {
    "todo": frozenset({"in_progress", "paused", "completed", "skipped", "cancelled", "archived"}),
    "in_progress": frozenset({"todo", "paused", "completed", "skipped", "cancelled", "archived"}),
    "paused": frozenset({"todo", "in_progress", "completed", "skipped", "cancelled", "archived"}),
    "completed": frozenset({"todo", "in_progress", "archived"}),
    "skipped": frozenset({"todo", "in_progress", "archived"}),
    "cancelled": frozenset({"todo", "archived"}),
    "archived": frozenset({"todo"}),
}


def can_transition(current: str, new: str) -> bool:
    return current == new or new in TRANSITIONS[current]
