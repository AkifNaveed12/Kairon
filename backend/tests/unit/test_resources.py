import pytest
from pydantic import ValidationError

from app.modules.resources.domain import normalize_url, provider
from app.modules.resources.schemas import ResourceCreate


def test_normalizes_http_urls() -> None:
    assert normalize_url("  HTTPS://Docs.Python.org/3/Tutorial  ") == "https://docs.python.org/3/Tutorial"
    assert normalize_url("http://example.com:8080/a?b=1#c") == "http://example.com:8080/a?b=1#c"
    assert provider("https://www.youtube.com/watch?v=1") == "youtube.com"


@pytest.mark.parametrize(
    "bad",
    [
        "javascript:alert(1)",
        "JaVaScRiPt:alert(1)",
        "file:///etc/passwd",
        "intent://scan/#Intent;scheme=zxing;end",
        "data:text/html,<script>alert(1)</script>",
        "ftp://example.com/file",
        "https://",
        "https://localhost",
        "https://user:pass@example.com",
        "https://exa mple.com",
        "https://example.com/\x00",
        "https://example.com/" + "a" * 2100,
        "example.com",
    ],
)
def test_rejects_unsafe_or_malformed_urls(bad: str) -> None:
    with pytest.raises(ValueError):
        normalize_url(bad)


def test_resource_schema_limits() -> None:
    assert ResourceCreate(url="https://cs50.harvard.edu").url == "https://cs50.harvard.edu"
    for bad in (
        {"url": "javascript:alert(1)"},
        {"title": "x", "metadata": {"blob": "y" * 3000}},
        {"title": "x", "type": "podcast"},
        {"title": "x", "progress_percent": 101},
    ):
        with pytest.raises(ValidationError):
            ResourceCreate.model_validate(bad)
