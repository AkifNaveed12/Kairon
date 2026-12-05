"""Provider-neutral integration failures shared by every adapter (Google Calendar, GitHub, Notion, YouTube)."""


class IntegrationProviderError(Exception):
    """Base error for external integration failures."""


class ReauthRequiredError(IntegrationProviderError):
    """The provider rejected or revoked the stored credentials (401 / invalid_grant)."""


class SyncCursorExpiredError(IntegrationProviderError):
    """The provider no longer accepts the stored incremental-sync cursor (e.g. Google 410 Gone)."""


class ProviderUnavailableError(IntegrationProviderError):
    """Upstream 429/5xx/timeouts; local planning keeps working."""


class ResourceGoneError(IntegrationProviderError):
    """A linked external object (repository, page, video) was deleted or made private."""
