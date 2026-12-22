from datetime import UTC, datetime
from zoneinfo import ZoneInfo

import pytest

from app.core.errors import AppError
from app.modules.integrations.ical import check_url, parse

TZ = ZoneInfo("Asia/Karachi")
ICS = """BEGIN:VCALENDAR\r
BEGIN:VEVENT\r
UID:os-lab@google.com\r
DTSTART;TZID=Asia/Karachi:20261214T133000\r
DTEND;TZID=Asia/Karachi:20261214T163000\r
RRULE:FREQ=WEEKLY;BYDAY=MO;UNTIL=20270131T000000Z\r
EXDATE;TZID=Asia/Karachi:20261221T133000\r
SUMMARY:Operating Systems Lab\\, Lab 3\r
LOCATION:Lab 3\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:os-lab@google.com\r
RECURRENCE-ID;TZID=Asia/Karachi:20261228T133000\r
DTSTART;TZID=Asia/Karachi:20261228T140000\r
DTEND;TZID=Asia/Karachi:20261228T170000\r
SUMMARY:OS Lab (moved)\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:dentist\r
DTSTART:20261216T100000Z\r
DURATION:PT45M\r
SUMMARY:Dentist with a very long title that is\r
  folded\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:holiday\r
DTSTART;VALUE=DATE:20261225\r
DTEND;VALUE=DATE:20261226\r
SUMMARY:Holiday\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:gone\r
STATUS:CANCELLED\r
DTSTART:20261217T100000Z\r
DTEND:20261217T110000Z\r
END:VEVENT\r
END:VCALENDAR\r
"""


def test_parses_recurring_exceptions_overrides_and_skips_all_day_and_cancelled() -> None:
    out = parse(ICS, TZ, datetime(2026, 12, 13, tzinfo=UTC), datetime(2027, 1, 10, tzinfo=UTC))
    labs = [e for e in out if e.external_id.startswith("ics:os-lab")]
    starts = [e.start_at.astimezone(TZ).strftime("%m-%d %H:%M") for e in sorted(labs, key=lambda e: e.start_at)]
    assert starts == ["12-14 13:30", "12-28 14:00", "01-04 13:30"]  # 21st excluded, 28th moved
    first = min(labs, key=lambda e: e.start_at)
    assert first.title == "Operating Systems Lab, Lab 3" and first.location == "Lab 3"
    assert first.timezone == "Asia/Karachi" and (first.end_at - first.start_at).seconds == 3 * 3600
    dentist = next(e for e in out if e.external_id.startswith("ics:dentist"))
    assert dentist.title == "Dentist with a very long title that is folded"
    assert (dentist.end_at - dentist.start_at).seconds == 45 * 60
    assert not any("holiday" in e.external_id or "gone" in e.external_id for e in out)
    assert len({e.external_id for e in out}) == len(out)


@pytest.mark.parametrize(
    "url",
    [
        "http://calendar.google.com/calendar/ical/x/private-abc/basic.ics",
        "https://evil.example.com/calendar/ical/x/basic.ics",
        "https://calendar.google.com.evil.com/calendar/ical/x/basic.ics",
        "https://user@calendar.google.com/calendar/ical/x/basic.ics",
        "https://calendar.google.com:8443/calendar/ical/x/basic.ics",
        "https://calendar.google.com/calendar/embed?src=x",
    ],
)
def test_only_google_ical_links_are_fetched(url: str) -> None:
    with pytest.raises(AppError):
        check_url(url)


def test_webcal_link_is_accepted() -> None:
    url = "webcal://calendar.google.com/calendar/ical/me%40gmail.com/private-abc/basic.ics"
    assert check_url(url).startswith("https://calendar.google.com/")
