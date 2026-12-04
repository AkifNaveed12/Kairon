"""Roadmap structure rules (doc 11 §14–17): no parent cycles, bounded nesting, acyclic prerequisites, progress."""

from collections.abc import Iterable, Mapping
from uuid import UUID

MAX_DEPTH = 5  # a step, its sub-steps, … — deeper payloads are rejected
MAX_ITEMS = 500


def depth(parents: Mapping[UUID, UUID | None], item: UUID | None) -> int:
    """1 for a top-level item; walks up `parents`. Bounded, so a corrupt cycle can't loop forever."""
    d = 0
    while item is not None and d <= MAX_ITEMS:
        d += 1
        item = parents.get(item)
    return d


def parent_creates_cycle(parents: Mapping[UUID, UUID | None], item: UUID, new_parent: UUID | None) -> bool:
    """True when `new_parent` is `item` itself or one of its descendants."""
    node, steps = new_parent, 0
    while node is not None and steps <= MAX_ITEMS:
        if node == item:
            return True
        node, steps = parents.get(node), steps + 1
    return False


def subtree_height(parents: Mapping[UUID, UUID | None], item: UUID) -> int:
    """Levels in `item`'s subtree including itself (1 = leaf)."""
    children: dict[UUID, list[UUID]] = {}
    for child, parent in parents.items():
        if parent is not None:
            children.setdefault(parent, []).append(child)

    def height(node: UUID, seen: int) -> int:
        if seen > MAX_DEPTH:
            return seen
        return 1 + max((height(c, seen + 1) for c in children.get(node, ())), default=0)

    return height(item, 1)


def prerequisites_create_cycle(edges: Mapping[UUID, Iterable[UUID]], item: UUID, prerequisites: Iterable[UUID]) -> bool:
    """True when giving `item` these prerequisites makes it (transitively) depend on itself."""
    stack, seen = list(prerequisites), set()
    while stack:
        node = stack.pop()
        if node == item:
            return True
        if node not in seen:
            seen.add(node)
            stack.extend(edges.get(node, ()))
    return False


def progress(statuses: Iterable[str]) -> tuple[int, int, int]:
    """(completed, counted, percent); skipped items leave the denominator."""
    values = list(statuses)
    counted = sum(s != "skipped" for s in values)
    completed = sum(s == "completed" for s in values)
    return completed, counted, (round(100 * completed / counted) if counted else 0)
