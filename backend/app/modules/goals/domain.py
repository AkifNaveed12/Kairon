"""Goal lifecycle (doc 11 §13): which status changes are allowed. Archive is the soft delete."""

TRANSITIONS: dict[str, frozenset[str]] = {
    "planned": frozenset({"active", "archived"}),
    "active": frozenset({"planned", "paused", "completed", "archived"}),
    "paused": frozenset({"active", "archived"}),
    "completed": frozenset({"active", "archived"}),  # reopen
    "archived": frozenset({"active"}),  # restore
}


def can_transition(current: str, new: str) -> bool:
    return current == new or new in TRANSITIONS[current]
