from datetime import UTC, date, datetime, time, timedelta
from zoneinfo import ZoneInfo

from app.modules.availability.domain import Rule, free_windows, merge, subtract
from app.modules.calendar.domain import EventSpec, expand, first_overlap

KHI = ZoneInfo("Asia/Karachi")  # UTC+5, no DST
NY = ZoneInfo("America/New_York")  # DST starts 2026-03-08, ends 2026-11-01


def at(tz: ZoneInfo, y: int, m: int, d: int, h: int, mi: int = 0) -> datetime:
    return datetime(y, m, d, h, mi, tzinfo=tz).astimezone(UTC)


def lecture(**kw: object) -> EventSpec:
    base: dict[str, object] = {
        "id": None,
        "title": "Lecture",
        "start_at": at(KHI, 2026, 9, 21, 8),  # Monday
        "end_at": at(KHI, 2026, 9, 21, 10),
        "timezone": "Asia/Karachi",
        "weekdays": frozenset({1, 3}),
    }
    return EventSpec(**(base | kw))  # type: ignore[arg-type]


def test_one_off_event_only_in_overlapping_window() -> None:
    e = lecture(weekdays=None)
    assert len(expand(e, at(KHI, 2026, 9, 21, 0), at(KHI, 2026, 9, 22, 0))) == 1
    assert expand(e, at(KHI, 2026, 9, 21, 10), at(KHI, 2026, 9, 22, 0)) == []  # touching edge


def test_weekly_recurrence_expands_only_requested_window() -> None:
    occ = expand(lecture(), at(KHI, 2026, 9, 21, 0), at(KHI, 2026, 10, 5, 0))
    assert [o.start_at.astimezone(KHI).strftime("%a %d %H:%M") for o in occ] == [
        "Mon 21 08:00",
        "Wed 23 08:00",
        "Mon 28 08:00",
        "Wed 30 08:00",
    ]
    assert all(o.recurring and o.end_at - o.start_at == timedelta(hours=2) for o in occ)


def test_recurrence_respects_first_date_and_until() -> None:
    e = lecture(until=date(2026, 9, 28))
    occ = expand(e, at(KHI, 2026, 9, 1, 0), at(KHI, 2026, 12, 1, 0))
    assert [o.start_at.astimezone(KHI).day for o in occ] == [21, 23, 28]


def test_recurrence_keeps_local_time_across_dst() -> None:
    e = lecture(start_at=at(NY, 2026, 3, 2, 9), end_at=at(NY, 2026, 3, 2, 10), timezone="America/New_York",
                weekdays=frozenset({1}))  # fmt: skip
    occ = expand(e, at(NY, 2026, 3, 1, 0), at(NY, 2026, 3, 17, 0))
    assert [o.start_at.astimezone(NY).hour for o in occ] == [9, 9, 9]
    assert [o.start_at.hour for o in occ] == [14, 13, 13]  # UTC shifts by an hour after DST starts


def test_overnight_event_ends_next_day() -> None:
    e = lecture(start_at=at(KHI, 2026, 9, 21, 22), end_at=at(KHI, 2026, 9, 22, 6), weekdays=frozenset({1}))
    (o,) = expand(e, at(KHI, 2026, 9, 21, 0), at(KHI, 2026, 9, 23, 0))
    assert o.end_at - o.start_at == timedelta(hours=8)


def test_first_overlap_finds_clash_and_ignores_touching() -> None:
    window = (at(KHI, 2026, 9, 21, 0), at(KHI, 2026, 10, 21, 0))
    mine = expand(lecture(), *window)
    touching = expand(lecture(start_at=at(KHI, 2026, 9, 23, 10), end_at=at(KHI, 2026, 9, 23, 11),
                              weekdays=frozenset({3})), *window)  # fmt: skip
    assert first_overlap(mine, touching) is None
    clash = expand(lecture(title="Lab", start_at=at(KHI, 2026, 10, 7, 9, 30), end_at=at(KHI, 2026, 10, 7, 11),
                           weekdays=None), *window)  # fmt: skip
    found = first_overlap(mine, clash)
    assert found is not None and found[1].title == "Lab"


def test_merge_and_subtract() -> None:
    d = datetime(2026, 1, 1, tzinfo=UTC)

    def h(a: int, b: int) -> tuple[datetime, datetime]:
        return d + timedelta(hours=a), d + timedelta(hours=b)

    assert merge([h(5, 7), h(1, 3), h(3, 4), h(6, 9)]) == [h(1, 4), h(5, 9)]
    assert subtract([h(0, 10)], [h(2, 3), h(5, 6)]) == [h(0, 2), h(3, 5), h(6, 10)]
    assert subtract([h(0, 4), h(6, 10)], [h(3, 7)]) == [h(0, 3), h(7, 10)]
    assert subtract([h(0, 4)], [h(0, 4)]) == []


def test_free_windows_rules_minus_events_and_sleep() -> None:
    monday = date(2026, 9, 21)
    rules = [
        Rule(1, time(8), time(22), "available"),
        Rule(1, time(23), time(7), "sleep"),  # overnight
    ]
    busy = [(at(KHI, 2026, 9, 21, 9), at(KHI, 2026, 9, 21, 11))]
    windows = free_windows(rules, busy, KHI, monday, monday)
    local = [(s.astimezone(KHI).strftime("%H:%M"), e.astimezone(KHI).strftime("%H:%M")) for s, e in windows]
    assert local == [("08:00", "09:00"), ("11:00", "22:00")]


def test_free_windows_without_available_rules_use_whole_day_minus_sleep() -> None:
    sunday = date(2026, 9, 20)
    rules = [Rule(6, time(23), time(7), "sleep"), Rule(7, time(23), time(7), "sleep")]
    windows = free_windows(rules, [], KHI, sunday, sunday)
    local = [(s.astimezone(KHI).strftime("%H:%M"), e.astimezone(KHI).strftime("%H:%M")) for s, e in windows]
    assert local == [("07:00", "23:00")]  # Saturday's sleep spills into Sunday morning


def test_free_windows_respect_validity_and_inactive_rules() -> None:
    monday = date(2026, 9, 21)
    rules = [
        Rule(1, time(8), time(12), "available", valid_until=date(2026, 9, 20)),
        Rule(1, time(13), time(14), "available", is_active=False),
        Rule(1, time(15), time(16), "available"),
    ]
    (window,) = free_windows(rules, [], KHI, monday, monday)
    assert window[0].astimezone(KHI).hour == 15


def test_free_windows_dst_day_is_23_hours() -> None:
    dst_day = date(2026, 3, 8)
    (window,) = free_windows([], [], NY, dst_day, dst_day)
    assert window[1] - window[0] == timedelta(hours=23)
