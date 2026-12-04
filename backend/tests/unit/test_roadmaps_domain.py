from uuid import uuid4

from app.modules.roadmaps.domain import (
    MAX_DEPTH,
    depth,
    parent_creates_cycle,
    prerequisites_create_cycle,
    progress,
    subtree_height,
)

a, b, c, d = (uuid4() for _ in range(4))
PARENTS = {a: None, b: a, c: b, d: None}  # a > b > c, d top-level


def test_depth_and_subtree_height() -> None:
    assert depth(PARENTS, None) == 0
    assert depth(PARENTS, a) == 1 and depth(PARENTS, c) == 3
    assert subtree_height(PARENTS, a) == 3 and subtree_height(PARENTS, c) == 1


def test_parent_cycles() -> None:
    assert parent_creates_cycle(PARENTS, a, a)
    assert parent_creates_cycle(PARENTS, a, c)  # into its own grandchild
    assert not parent_creates_cycle(PARENTS, c, d)
    assert not parent_creates_cycle(PARENTS, a, None)


def test_depth_is_bounded_even_for_corrupt_data() -> None:
    loop = {a: b, b: a}
    assert depth(loop, a) > MAX_DEPTH  # terminates
    assert not parent_creates_cycle(loop, c, a)  # terminates


def test_prerequisite_cycles() -> None:
    edges = {b: {a}, c: {b}}  # c needs b needs a
    assert prerequisites_create_cycle(edges, a, {c})
    assert prerequisites_create_cycle(edges, a, {a})
    assert not prerequisites_create_cycle(edges, d, {c})
    assert not prerequisites_create_cycle(edges, c, {a})


def test_progress_ignores_skipped() -> None:
    assert progress([]) == (0, 0, 0)
    assert progress(["completed", "todo", "skipped"]) == (1, 2, 50)
    assert progress(["skipped"]) == (0, 0, 0)
