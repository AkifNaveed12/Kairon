from typing import Annotated
from zoneinfo import available_timezones

from pydantic import AfterValidator, Field

_TIMEZONES = available_timezones()


def _iana(value: str) -> str:
    if value not in _TIMEZONES:
        raise ValueError("Timezone must be a valid IANA name, e.g. Asia/Karachi.")
    return value


def _clean(value: str) -> str:
    value = value.strip()
    if not value:
        raise ValueError("Cannot be blank.")
    return value


IanaTimezone = Annotated[str, Field(max_length=64), AfterValidator(_iana)]
Title = Annotated[str, Field(min_length=1, max_length=200), AfterValidator(_clean)]
