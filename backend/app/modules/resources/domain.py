"""Resource URL rules (planning.md Phase 5, API spec §128–129): only http(s) links a browser can open safely."""

from urllib.parse import urlsplit, urlunsplit

MAX_URL = 2048


def normalize_url(raw: str) -> str:
    """Trimmed http(s) URL with a lower-case host; ValueError for anything else (javascript:, file:, intent:…)."""
    url = raw.strip()
    if len(url) > MAX_URL:
        raise ValueError(f"Links can be at most {MAX_URL} characters.")
    if any(c.isspace() or ord(c) < 32 for c in url):
        raise ValueError("Links can't contain spaces or control characters.")
    parts = urlsplit(url)
    if parts.scheme.lower() not in ("http", "https"):
        raise ValueError("Only http and https links are allowed.")
    if not parts.hostname or "." not in parts.hostname.strip("."):
        raise ValueError("Enter a full web address, e.g. https://docs.python.org.")
    if parts.username or parts.password:
        raise ValueError("Links can't contain a username or password.")
    netloc = parts.hostname.lower() + (f":{parts.port}" if parts.port else "")
    return urlunsplit((parts.scheme.lower(), netloc, parts.path, parts.query, parts.fragment))


def provider(url: str) -> str:
    host = urlsplit(url).hostname or ""
    return host.removeprefix("www.")[:100]
