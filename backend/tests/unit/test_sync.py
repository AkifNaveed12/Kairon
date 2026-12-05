import pytest

from app.core.errors import AppError
from app.shared.sync import parse_if_match, resolve_expected_version


def test_parse_if_match_variants() -> None:
    assert parse_if_match(None) is None
    assert parse_if_match("   ") is None
    assert parse_if_match("3") == 3
    assert parse_if_match('"4"') == 4
    assert parse_if_match('W/"5"') == 5
    assert parse_if_match("version-12") == 12
    assert parse_if_match("VERSION-7") == 7

    for bad in ("abc", "0", "version-0", '"3" extra'):
        with pytest.raises(AppError) as exc:
            parse_if_match(bad)
        assert exc.value.status == 422


def test_resolve_expected_version_conflict() -> None:
    assert resolve_expected_version(2, '"2"') == 2
    assert resolve_expected_version(None, 'W/"4"') == 4
    assert resolve_expected_version(5, None) == 5

    with pytest.raises(AppError) as exc:
        resolve_expected_version(2, '"3"')
    assert exc.value.status == 409 and exc.value.code == "VERSION_CONFLICT"
