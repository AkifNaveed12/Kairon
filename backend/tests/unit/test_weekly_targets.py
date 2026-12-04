from datetime import UTC, date, datetime
from zoneinfo import ZoneInfo

from app.modules.weekly_targets.domain import current_week, monday, percent, week_bounds


def test_monday_normalizes_any_day() -> None:
    assert monday(date(2026, 12, 2)) == date(2026, 11, 30)  # Wednesday → Monday
    assert monday(date(2026, 11, 30)) == date(2026, 11, 30)
    assert monday(date(2026, 12, 6)) == date(2026, 11, 30)  # Sunday belongs to the week before


def test_current_week_uses_the_users_timezone() -> None:
    sunday_night_utc = datetime(2026, 12, 6, 20, 0, tzinfo=UTC)  # already Monday in Karachi (+5)
    assert current_week(ZoneInfo("UTC"), sunday_night_utc) == date(2026, 11, 30)
    assert current_week(ZoneInfo("Asia/Karachi"), sunday_night_utc) == date(2026, 12, 7)


def test_week_bounds_across_dst() -> None:
    start, end = week_bounds(date(2026, 3, 23), ZoneInfo("Europe/Berlin"))  # clocks go forward on Sun 29 Mar
    assert start == datetime(2026, 3, 22, 23, 0, tzinfo=UTC)
    assert (end - start).total_seconds() == 167 * 3600


def test_percent_caps_at_100() -> None:
    assert (percent(0, 3), percent(1, 3), percent(5, 3)) == (0, 33, 100)
