"""Google Calendar via its iCal address (no OAuth) against Google's real public holiday feed.

Opt in: KAIRON_TEST_ENV=real
"""

import pytest
from httpx import AsyncClient

from tests.conftest import REAL_ENV
from tests.integration.conftest import TestUser

pytestmark = pytest.mark.skipif(not REAL_ENV, reason="needs KAIRON_TEST_ENV=real and backend/.env")

FEED = "https://calendar.google.com/calendar/ical/en.pk%23holiday%40group.v.calendar.google.com/public/basic.ics"


async def test_ical_link_connects_syncs_and_disconnects(api: AsyncClient, users: tuple[TestUser, TestUser]) -> None:
    a, _ = users
    for bad in (
        "https://example.com/calendar/ical/x/basic.ics",
        "https://calendar.google.com/calendar/ical/nope/basic.ics",
    ):
        res = await api.post("/api/v1/integrations/google-calendar/ical", json={"url": bad}, headers=a.headers)
        assert res.status_code == 422, res.text

    res = await api.post("/api/v1/integrations/google-calendar/ical", json={"url": FEED}, headers=a.headers)
    assert res.status_code == 200, res.text
    assert res.json()["status"] == "completed"
    listed = (await api.get("/api/v1/integrations", headers=a.headers)).json()["items"]
    google = next(i for i in listed if i["provider"] == "google_calendar")
    assert google["status"] == "connected"

    again = await api.post("/api/v1/integrations/google-calendar/sync", json={}, headers=a.headers)
    assert again.status_code == 200 and again.json()["status"] == "completed", again.text
    assert again.json()["created"] == 0  # idempotent

    out = await api.post("/api/v1/integrations/google-calendar/disconnect", headers=a.headers)
    assert out.status_code == 200 and out.json()["status"] == "disconnected"
