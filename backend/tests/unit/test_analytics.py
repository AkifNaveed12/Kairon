"""Unit tests for Phase 22 timezone-aware analytics bucketing and trend math."""

from datetime import UTC, date, datetime
from zoneinfo import ZoneInfo

from app.modules.analytics.domain import BlockFact, ProgressFact, build_daily_buckets, safe_rate, trend_delta_percent


def test_local_timezone_bucketing_across_midnight_and_trend_zero_baseline() -> None:
    tz = ZoneInfo("Asia/Karachi")  # UTC+5
    # 2026-12-04 20:00 UTC is 2026-12-05 01:00 AM in Asia/Karachi!
    buckets = build_daily_buckets(
        date(2026, 12, 4),
        date(2026, 12, 5),
        tz,
        blocks=[
            BlockFact(
                datetime(2026, 12, 4, 20, 0, tzinfo=UTC),
                datetime(2026, 12, 4, 21, 0, tzinfo=UTC),
                "completed",
            ),
            BlockFact(
                datetime(2026, 12, 5, 10, 0, tzinfo=UTC),
                datetime(2026, 12, 5, 10, 45, tzinfo=UTC),
                "missed",
            ),
            # Cancelled blocks do not pollute planned totals.
            BlockFact(
                datetime(2026, 12, 5, 12, 0, tzinfo=UTC),
                datetime(2026, 12, 5, 13, 0, tzinfo=UTC),
                "cancelled",
            ),
        ],
        progress=[ProgressFact(datetime(2026, 12, 4, 20, 30, tzinfo=UTC), 55, "completed")],
        rescheduled_at=[datetime(2026, 12, 5, 11, 0, tzinfo=UTC)],
        available_by_day={date(2026, 12, 4): 180, date(2026, 12, 5): 240},
    )

    assert len(buckets) == 2
    dec4, dec5 = buckets
    assert dec4.planned_minutes == 0
    assert dec4.available_minutes == 180
    assert dec5.planned_minutes == 105
    assert dec5.actual_minutes == 55
    assert dec5.completed_sessions == 1
    assert dec5.missed_sessions == 1
    assert dec5.rescheduled_sessions == 1
    assert safe_rate(55, 105) == 0.524
    assert safe_rate(10, 0) == 0.0
    assert trend_delta_percent(60, 0) is None
    assert trend_delta_percent(90, 60) == 50.0
