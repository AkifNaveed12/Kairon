"""Free time = available rules − (sleep/blocked rules ∪ fixed events). Pure and deterministic (doc 10 §35–41)."""

from collections.abc import Iterable
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta
from zoneinfo import ZoneInfo

from app.shared.time import days, local_datetime

Interval = tuple[datetime, datetime]


@dataclass(frozen=True)
class Rule:
    weekday: int  # ISO, Monday = 1
    start_time: time
    end_time: time  # <= start_time means the window ends the next day
    kind: str  # available | blocked | sleep
    valid_from: date | None = None
    valid_until: date | None = None
    is_active: bool = True

    def applies_on(self, day: date) -> bool:
        return (
            self.is_active
            and day.isoweekday() == self.weekday
            and (self.valid_from is None or day >= self.valid_from)
            and (self.valid_until is None or day <= self.valid_until)
        )

    def interval_on(self, day: date, tz: ZoneInfo) -> Interval:
        end_day = day + timedelta(days=1) if self.end_time <= self.start_time else day
        return local_datetime(day, self.start_time, tz), local_datetime(end_day, self.end_time, tz)


def merge(intervals: Iterable[Interval]) -> list[Interval]:
    """Union of intervals, sorted. Touching intervals join so availability is never double-counted."""
    merged: list[Interval] = []
    for start, end in sorted(i for i in intervals if i[1] > i[0]):
        if merged and start <= merged[-1][1]:
            merged[-1] = (merged[-1][0], max(merged[-1][1], end))
        else:
            merged.append((start, end))
    return merged


def subtract(base: list[Interval], remove: list[Interval]) -> list[Interval]:
    """base − remove; both must be merged (sorted, non-overlapping)."""
    result: list[Interval] = []
    j = 0
    for start, end in base:
        cursor = start
        while j < len(remove) and remove[j][1] <= cursor:
            j += 1
        k = j
        while k < len(remove) and remove[k][0] < end:
            if remove[k][0] > cursor:
                result.append((cursor, remove[k][0]))
            cursor = max(cursor, remove[k][1])
            k += 1
        if cursor < end:
            result.append((cursor, end))
    return result


def free_windows(rules: list[Rule], busy: list[Interval], tz: ZoneInfo, first: date, last: date) -> list[Interval]:
    """Free windows between the start of `first` and the end of `last` (local days in `tz`).

    With no `available` rules the whole day counts as available (minus sleep/blocked/busy); planning preferences
    (Phase 10) narrow this further.
    """
    window = (local_datetime(first, time.min, tz), local_datetime(last + timedelta(days=1), time.min, tz))
    has_available = any(r.kind == "available" and r.is_active for r in rules)
    available: list[Interval] = []
    unavailable: list[Interval] = list(busy)
    for day in days(first - timedelta(days=1), last):  # the previous day's overnight rules spill into `first`
        for rule in rules:
            if rule.applies_on(day):
                (available if rule.kind == "available" else unavailable).append(rule.interval_on(day, tz))
    if not has_available:
        available = [window]
    clipped = [(max(s, window[0]), min(e, window[1])) for s, e in merge(available)]
    return subtract(merge(clipped), merge(unavailable))
