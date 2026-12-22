"""Planning preferences domain model, defaults, validation & sleep intervals (planning.md §25)."""

from dataclasses import dataclass
from datetime import date, datetime, time, timedelta
from typing import Any, Literal
from zoneinfo import ZoneInfo

from app.modules.availability.domain import Interval, Rule
from app.shared.time import local_datetime

DayMode = Literal["minimum", "normal", "deep_work"]

DEFAULT_DAY_MODE: DayMode = "normal"
DEFAULT_MIN_DAY_MINUTES = 60
DEFAULT_NORMAL_DAY_MINUTES = 180
DEFAULT_DEEP_WORK_DAY_MINUTES = 300
DEFAULT_PREFERRED_SESSION_MINUTES = 60
DEFAULT_BREAK_MINUTES = 10
DEFAULT_LATEST_WORK_TIME = "22:00"
DEFAULT_SLEEP_START = "23:00"
DEFAULT_SLEEP_END = "07:00"
DEFAULT_MAX_SLEEP_DELAY_MINUTES = 0

_VALID_DAY_MODES = frozenset({"minimum", "normal", "deep_work"})
_MIN_SLEEP_MINUTES = 240
_MAX_SLEEP_MINUTES = 840


def parse_hhmm(value: str) -> time:
    parts = value.strip().split(":")
    if len(parts) != 2 or not (parts[0].isdigit() and parts[1].isdigit()):
        raise ValueError("Use HH:MM 24-hour format.")
    hour, minute = int(parts[0]), int(parts[1])
    if not (0 <= hour <= 23 and 0 <= minute <= 59):
        raise ValueError("Use HH:MM 24-hour format.")
    return time(hour, minute)


def _minutes_since_midnight(t: time) -> int:
    return t.hour * 60 + t.minute


def _sleep_duration_minutes(start: time, end: time) -> int:
    s = _minutes_since_midnight(start)
    e = _minutes_since_midnight(end)
    return (e - s) % (24 * 60)


def _is_strictly_inside_sleep(cutoff: time, sleep_start: time, sleep_end: time) -> bool:
    c = _minutes_since_midnight(cutoff)
    s = _minutes_since_midnight(sleep_start)
    e = _minutes_since_midnight(sleep_end)
    if s < e:
        return s < c < e
    return c > s or c < e


@dataclass(frozen=True)
class PlanningPreferences:
    day_mode: DayMode = DEFAULT_DAY_MODE
    minimum_day_minutes: int = DEFAULT_MIN_DAY_MINUTES
    normal_day_minutes: int = DEFAULT_NORMAL_DAY_MINUTES
    deep_work_day_minutes: int = DEFAULT_DEEP_WORK_DAY_MINUTES
    preferred_session_minutes: int = DEFAULT_PREFERRED_SESSION_MINUTES
    break_minutes: int = DEFAULT_BREAK_MINUTES
    latest_work_time: str = DEFAULT_LATEST_WORK_TIME
    sleep_start: str = DEFAULT_SLEEP_START
    sleep_end: str = DEFAULT_SLEEP_END
    # Minutes past sleep_start the planner may use, only to keep a weekly goal from falling short.
    max_sleep_delay_minutes: int = DEFAULT_MAX_SLEEP_DELAY_MINUTES

    @property
    def active_day_budget_minutes(self) -> int:
        if self.day_mode == "minimum":
            return self.minimum_day_minutes
        if self.day_mode == "deep_work":
            return self.deep_work_day_minutes
        return self.normal_day_minutes

    @property
    def latest_work_time_obj(self) -> time:
        return parse_hhmm(self.latest_work_time)

    @property
    def sleep_start_obj(self) -> time:
        return parse_hhmm(self.sleep_start)

    @property
    def sleep_end_obj(self) -> time:
        return parse_hhmm(self.sleep_end)

    def to_dict(self) -> dict[str, Any]:
        return {
            "day_mode": self.day_mode,
            "minimum_day_minutes": self.minimum_day_minutes,
            "normal_day_minutes": self.normal_day_minutes,
            "deep_work_day_minutes": self.deep_work_day_minutes,
            "preferred_session_minutes": self.preferred_session_minutes,
            "break_minutes": self.break_minutes,
            "latest_work_time": self.latest_work_time,
            "sleep_start": self.sleep_start,
            "sleep_end": self.sleep_end,
            "max_sleep_delay_minutes": self.max_sleep_delay_minutes,
            "active_day_budget_minutes": self.active_day_budget_minutes,
        }

    @classmethod
    def from_raw(cls, raw: dict[str, Any] | None) -> "PlanningPreferences":
        data = raw or {}
        mode_raw = str(data.get("day_mode", DEFAULT_DAY_MODE))
        day_mode: DayMode = (
            mode_raw  # type: ignore[assignment]
            if mode_raw in _VALID_DAY_MODES
            else DEFAULT_DAY_MODE
        )
        return cls(
            day_mode=day_mode,
            minimum_day_minutes=int(data.get("minimum_day_minutes", DEFAULT_MIN_DAY_MINUTES)),
            normal_day_minutes=int(data.get("normal_day_minutes", DEFAULT_NORMAL_DAY_MINUTES)),
            deep_work_day_minutes=int(data.get("deep_work_day_minutes", DEFAULT_DEEP_WORK_DAY_MINUTES)),
            preferred_session_minutes=int(data.get("preferred_session_minutes", DEFAULT_PREFERRED_SESSION_MINUTES)),
            break_minutes=int(data.get("break_minutes", DEFAULT_BREAK_MINUTES)),
            latest_work_time=str(data.get("latest_work_time", DEFAULT_LATEST_WORK_TIME)),
            sleep_start=str(data.get("sleep_start", DEFAULT_SLEEP_START)),
            sleep_end=str(data.get("sleep_end", DEFAULT_SLEEP_END)),
            max_sleep_delay_minutes=int(data.get("max_sleep_delay_minutes", DEFAULT_MAX_SLEEP_DELAY_MINUTES)),
        )


def validate_preferences(prefs: PlanningPreferences) -> dict[str, str]:
    """Validate bounds and inter-field consistency; returns `{field: message}`."""
    errors: dict[str, str] = {}
    if not (15 <= prefs.minimum_day_minutes <= 480):
        errors["minimum_day_minutes"] = "Minimum day length must be between 15 and 480 minutes."
    if not (30 <= prefs.normal_day_minutes <= 720):
        errors["normal_day_minutes"] = "Normal day length must be between 30 and 720 minutes."
    if not (60 <= prefs.deep_work_day_minutes <= 960):
        errors["deep_work_day_minutes"] = "Deep-work day length must be between 60 and 960 minutes."
    if prefs.minimum_day_minutes > prefs.normal_day_minutes:
        errors["minimum_day_minutes"] = "Minimum day length cannot exceed normal day length."
    if prefs.normal_day_minutes > prefs.deep_work_day_minutes:
        errors["deep_work_day_minutes"] = "Deep-work day length must be at least normal day length."
    if not (25 <= prefs.preferred_session_minutes <= 120):
        errors["preferred_session_minutes"] = "Preferred session length must be between 25 and 120 minutes."
    if not (0 <= prefs.max_sleep_delay_minutes <= 120):
        errors["max_sleep_delay_minutes"] = "Bedtime extension must be between 0 and 120 minutes."
    if not (0 <= prefs.break_minutes <= 60):
        errors["break_minutes"] = "Break length must be between 0 and 60 minutes."

    parsed_sleep_start: time | None = None
    parsed_sleep_end: time | None = None
    parsed_cutoff: time | None = None

    for key, val in (
        ("latest_work_time", prefs.latest_work_time),
        ("sleep_start", prefs.sleep_start),
        ("sleep_end", prefs.sleep_end),
    ):
        try:
            t = parse_hhmm(val)
            if key == "sleep_start":
                parsed_sleep_start = t
            elif key == "sleep_end":
                parsed_sleep_end = t
            else:
                parsed_cutoff = t
        except ValueError as exc:
            errors[key] = str(exc)

    if parsed_sleep_start is not None and parsed_sleep_end is not None:
        sleep_mins = _sleep_duration_minutes(parsed_sleep_start, parsed_sleep_end)
        if sleep_mins == 0:
            errors["sleep_end"] = "Sleep start and end cannot be the same time."
        elif not (_MIN_SLEEP_MINUTES <= sleep_mins <= _MAX_SLEEP_MINUTES):
            errors["sleep_end"] = "Sleep window must be between 4 and 14 hours."
        elif parsed_cutoff is not None and _is_strictly_inside_sleep(
            parsed_cutoff, parsed_sleep_start, parsed_sleep_end
        ):
            errors["latest_work_time"] = "Latest work cutoff conflicts with your sleep window."

    return errors


def sleep_rules_for_preferences(prefs: PlanningPreferences) -> list[Rule]:
    """Build daily `sleep` availability rules matching `prefs.sleep_start..sleep_end`."""
    s = prefs.sleep_start_obj
    e = prefs.sleep_end_obj
    return [Rule(weekday=wd, start_time=s, end_time=e, kind="sleep") for wd in range(1, 8)]


def sleep_intervals_for_range(
    prefs: PlanningPreferences,
    tz: ZoneInfo,
    first: date,
    last: date,
) -> list[Interval]:
    """Expand sleep windows across `[first - 1, last]` in `tz`."""
    rules = sleep_rules_for_preferences(prefs)
    intervals: list[Interval] = []
    cur = first - timedelta(days=1)
    while cur <= last:
        rule = rules[cur.isoweekday() - 1]
        intervals.append(rule.interval_on(cur, tz))
        cur += timedelta(days=1)
    return intervals


def waking_day(at: datetime, wake: time, tz: ZoneInfo) -> date:
    """The day a moment belongs to for a person: 00:30 before a 07:30 wake-up is still the previous evening."""
    local = at.astimezone(tz)
    return local.date() - timedelta(days=1) if local.time() < wake else local.date()


def block_ends_before_cutoff(start_at: datetime, end_at: datetime, cutoff: time, tz: ZoneInfo, wake: time) -> bool:
    """Return True if `[start_at, end_at)` ends by `cutoff` of its waking day (cutoffs after midnight included)."""
    day = waking_day(start_at, wake, tz)
    limit = local_datetime(day + timedelta(days=1) if cutoff < wake else day, cutoff, tz)
    return end_at <= limit


def local_cutoff_datetime(day: date, cutoff: time, tz: ZoneInfo) -> datetime:
    return local_datetime(day, cutoff, tz)
