"""Phase 20: quiet hours are evaluated in the user's timezone, including windows that cross midnight."""

from datetime import UTC, datetime, time

import pytest
from pydantic import ValidationError

from app.modules.notifications.schemas import PreferencesIn
from app.modules.notifications.service import quiet_until

NIGHT = (time(22, 0), time(7, 0))
LUNCH = (time(12, 0), time(13, 0))


@pytest.mark.parametrize(
    ("now", "tz", "window", "expected"),
    [
        # 23:30 in Karachi (UTC+5) is inside 22–07 → visible at 07:00 local next day = 02:00 UTC.
        (datetime(2026, 12, 5, 18, 30, tzinfo=UTC), "Asia/Karachi", NIGHT, datetime(2026, 12, 6, 2, 0, tzinfo=UTC)),
        # 05:00 local, after midnight, still inside → 07:00 the same local day.
        (datetime(2026, 12, 6, 0, 0, tzinfo=UTC), "Asia/Karachi", NIGHT, datetime(2026, 12, 6, 2, 0, tzinfo=UTC)),
        # 10:00 local is outside → now.
        (datetime(2026, 12, 6, 5, 0, tzinfo=UTC), "Asia/Karachi", NIGHT, datetime(2026, 12, 6, 5, 0, tzinfo=UTC)),
        # Same-day window, New York (UTC-5): 12:30 local → 13:00 local = 18:00 UTC.
        (
            datetime(2026, 12, 6, 17, 30, tzinfo=UTC),
            "America/New_York",
            LUNCH,
            datetime(2026, 12, 6, 18, 0, tzinfo=UTC),
        ),
        # End boundary is outside the window.
        (datetime(2026, 12, 6, 18, 0, tzinfo=UTC), "America/New_York", LUNCH, datetime(2026, 12, 6, 18, 0, tzinfo=UTC)),
    ],
)
def test_quiet_until(now: datetime, tz: str, window: tuple[time, time], expected: datetime) -> None:
    assert quiet_until(now, tz, *window) == expected


def test_no_quiet_hours_is_now() -> None:
    now = datetime(2026, 12, 6, 3, tzinfo=UTC)
    assert quiet_until(now, "UTC", None, None) == now


@pytest.mark.parametrize(
    "body",
    [
        {"quiet_hours_start": "22:00"},
        {"quiet_hours_start": "22:00", "quiet_hours_end": "22:00"},
        {"disabled_categories": ["marketing"]},
        {"extra": True},
    ],
)
def test_preferences_validation(body: dict[str, object]) -> None:
    with pytest.raises(ValidationError):
        PreferencesIn.model_validate(body)
