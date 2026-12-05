"""Pure behavioral signal & bounded personalization engine (doc 17 §31-41; no DB/IO)."""

from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Any
from zoneinfo import ZoneInfo

from app.modules.profile.preferences import PlanningPreferences

MIN_EVIDENCE_SESSIONS = 5
MIN_SESSION_MINUTES = 5
MAX_SESSION_MINUTES = 240
RECENCY_DAYS = 28
MAX_LOOKBACK_DAYS = 90


@dataclass(frozen=True)
class SessionObservation:
    """One factual execution observation derived from progress/schedule records (no private titles)."""

    occurred_at: datetime
    planned_minutes: int
    actual_minutes: int
    status: str  # completed | partial | missed | skipped


@dataclass(frozen=True)
class SignalItem:
    signal_type: str
    label: str
    summary: str
    confidence: str  # low | medium | high
    sample_count: int
    window_days: int
    value: Any


@dataclass(frozen=True)
class ProposalCandidate:
    category: str  # session_length | work_window | capacity | estimate_bias
    title: str
    explanation: str
    recommended_patch: dict[str, Any]
    evidence: dict[str, Any]
    dedupe_key: str


@dataclass(frozen=True)
class PersonalizationResult:
    preferred_window: str | None
    window_confidence: str | None
    effective_session_minutes: int | None
    estimate_bias_ratio: float | None
    completion_rate: float | None
    sample_count: int
    signals: list[SignalItem]
    proposals: list[ProposalCandidate]


def _recency_weight(occurred_at: datetime, now: datetime) -> float:
    age = now - occurred_at
    if age < timedelta(0):
        return 1.0
    if age <= timedelta(days=RECENCY_DAYS):
        return 2.0
    if age <= timedelta(days=MAX_LOOKBACK_DAYS):
        return 1.0
    return 0.0


def _bucket_for_hour(hour: int) -> str | None:
    if 5 <= hour < 12:
        return "morning"
    if 12 <= hour < 17:
        return "afternoon"
    if 17 <= hour < 23:
        return "evening"
    return None


def _round_to_5(value: float) -> int:
    return max(25, min(120, int(round(value / 5.0) * 5)))


def _confidence_level(count: int) -> str:
    if count >= 12:
        return "high"
    if count >= MIN_EVIDENCE_SESSIONS:
        return "medium"
    return "low"


def compute_personalization(
    observations: list[SessionObservation],
    prefs: PlanningPreferences,
    tz: ZoneInfo,
    now: datetime,
) -> PersonalizationResult:
    """Compute bounded, deterministic behavioral signals and proposals from recent history."""
    recent: list[tuple[SessionObservation, float]] = []
    for obs in observations:
        w = _recency_weight(obs.occurred_at, now)
        if w <= 0.0:
            continue
        if obs.status not in {"completed", "partial", "missed", "skipped"}:
            continue
        # Guard against negative/erroneous multi-hour outliers for active sessions.
        if obs.status in {"completed", "partial"} and not (
            MIN_SESSION_MINUTES <= obs.actual_minutes <= MAX_SESSION_MINUTES
        ):
            continue
        recent.append((obs, w))

    sample_count = len(recent)
    if sample_count < MIN_EVIDENCE_SESSIONS:
        return PersonalizationResult(
            preferred_window=None,
            window_confidence=None,
            effective_session_minutes=None,
            estimate_bias_ratio=None,
            completion_rate=None,
            sample_count=sample_count,
            signals=[],
            proposals=[],
        )

    signals: list[SignalItem] = []
    proposals: list[ProposalCandidate] = []

    # 1. Completion rate
    total_w = sum(w for _, w in recent)
    done_w = sum(w for obs, w in recent if obs.status == "completed")
    completion_rate = round(max(0.0, min(1.0, done_w / total_w)), 3)
    conf_all = _confidence_level(sample_count)
    signals.append(
        SignalItem(
            signal_type="completion_rate",
            label="Session completion rate",
            summary=f"Completed {round(completion_rate * 100)}% of {sample_count} weighted recent sessions.",
            confidence=conf_all,
            sample_count=sample_count,
            window_days=MAX_LOOKBACK_DAYS,
            value=completion_rate,
        )
    )
    if completion_rate < 0.60 and sample_count >= 6 and prefs.normal_day_minutes > 90:
        suggested_day = max(60, _round_to_5(prefs.normal_day_minutes * 0.8))
        if suggested_day <= prefs.normal_day_minutes - 30 and suggested_day >= prefs.minimum_day_minutes:
            proposals.append(
                ProposalCandidate(
                    category="capacity",
                    title="Ease daily study target",
                    explanation=(
                        f"Your recent completion rate is {round(completion_rate * 100)}% across "
                        f"{sample_count} sessions. Lowering Normal day capacity from "
                        f"{prefs.normal_day_minutes}m to {suggested_day}m can keep plans realistic."
                    ),
                    recommended_patch={"normal_day_minutes": suggested_day},
                    evidence={"completion_rate": completion_rate, "sample_count": sample_count},
                    dedupe_key=f"capacity:{suggested_day}",
                )
            )

    # 2. Effective session duration (from completed / meaningful partial work)
    worked = [(obs, w) for obs, w in recent if obs.status == "completed" and obs.actual_minutes >= MIN_SESSION_MINUTES]
    effective_minutes: int | None = None
    if len(worked) >= MIN_EVIDENCE_SESSIONS:
        worked_w = sum(w for _, w in worked)
        avg_mins = sum(obs.actual_minutes * w for obs, w in worked) / worked_w
        effective_minutes = _round_to_5(avg_mins)
        signals.append(
            SignalItem(
                signal_type="actual_session_length",
                label="Typical focus block",
                summary=(
                    f"Completed sessions average {effective_minutes} min "
                    f"(preference: {prefs.preferred_session_minutes}m)."
                ),
                confidence=_confidence_level(len(worked)),
                sample_count=len(worked),
                window_days=MAX_LOOKBACK_DAYS,
                value=effective_minutes,
            )
        )
        if abs(effective_minutes - prefs.preferred_session_minutes) >= 15:
            proposals.append(
                ProposalCandidate(
                    category="session_length",
                    title=f"Adjust preferred block to {effective_minutes}m",
                    explanation=(
                        f"Across {len(worked)} completed sessions, your typical block lasts "
                        f"{effective_minutes} minutes instead of {prefs.preferred_session_minutes} minutes."
                    ),
                    recommended_patch={"preferred_session_minutes": effective_minutes},
                    evidence={"effective_session_minutes": effective_minutes, "sample_count": len(worked)},
                    dedupe_key=f"session_length:{effective_minutes}",
                )
            )

    # 3. Estimate bias ratio (actual / planned)
    estimable = [
        (obs, w) for obs, w in worked if obs.planned_minutes >= 15 and obs.actual_minutes >= MIN_SESSION_MINUTES
    ]
    bias_ratio: float | None = None
    if len(estimable) >= MIN_EVIDENCE_SESSIONS:
        est_w = sum(w for _, w in estimable)
        raw_ratio = (
            sum(min(2.0, max(0.5, obs.actual_minutes / obs.planned_minutes)) * w for obs, w in estimable) / est_w
        )
        bias_ratio = round(max(0.50, min(2.00, raw_ratio)), 2)
        if bias_ratio >= 1.20:
            est_summary = f"Sessions typically take ~{bias_ratio:.2f}x longer than originally planned."
        elif bias_ratio <= 0.80:
            est_summary = f"Sessions usually wrap up faster (~{bias_ratio:.2f}x of planned time)."
        else:
            est_summary = f"Time estimates match reality closely ({bias_ratio:.2f}x of planned time)."
        signals.append(
            SignalItem(
                signal_type="estimate_bias",
                label="Estimate pace",
                summary=est_summary,
                confidence=_confidence_level(len(estimable)),
                sample_count=len(estimable),
                window_days=MAX_LOOKBACK_DAYS,
                value=bias_ratio,
            )
        )

    # 4. Typical productive time window
    bucket_weights: dict[str, float] = {"morning": 0.0, "afternoon": 0.0, "evening": 0.0}
    bucket_counts: dict[str, int] = {"morning": 0, "afternoon": 0, "evening": 0}
    for obs, w in worked:
        b = _bucket_for_hour(obs.occurred_at.astimezone(tz).hour)
        if b is not None:
            bucket_weights[b] += w
            bucket_counts[b] += 1
    total_bw = sum(bucket_weights.values())
    preferred_window: str | None = None
    window_confidence: str | None = None
    if total_bw > 0:
        ranked = sorted(bucket_weights.items(), key=lambda kv: (-kv[1], kv[0]))
        top_name, top_w = ranked[0]
        second_w = ranked[1][1]
        top_share = top_w / total_bw
        second_share = second_w / total_bw
        if (
            bucket_counts[top_name] >= MIN_EVIDENCE_SESSIONS
            and top_share >= 0.50
            and (top_share - second_share) >= 0.15
        ):
            preferred_window = top_name
            window_confidence = "high" if bucket_counts[top_name] >= 12 and top_share >= 0.60 else "medium"
            signals.append(
                SignalItem(
                    signal_type="typical_work_time",
                    label="Preferred focus window",
                    summary=(
                        f"{round(top_share * 100)}% of your completed sessions happened in the {top_name} "
                        f"({bucket_counts[top_name]} sessions)."
                    ),
                    confidence=window_confidence,
                    sample_count=bucket_counts[top_name],
                    window_days=MAX_LOOKBACK_DAYS,
                    value=top_name,
                )
            )

    return PersonalizationResult(
        preferred_window=preferred_window,
        window_confidence=window_confidence,
        effective_session_minutes=effective_minutes,
        estimate_bias_ratio=bias_ratio,
        completion_rate=completion_rate,
        sample_count=sample_count,
        signals=signals,
        proposals=proposals,
    )


def personalization_slot_bonus(
    start_at: datetime,
    tz: ZoneInfo,
    *,
    enabled: bool,
    preferred_window: str | None,
    window_confidence: str | None,
) -> float:
    """Bounded soft scheduler score bonus; never overrides availability, sleep, deadlines, or priority."""
    if not enabled or preferred_window is None or window_confidence not in {"medium", "high"}:
        return 0.0
    bucket = _bucket_for_hour(start_at.astimezone(tz).hour)
    if bucket != preferred_window:
        return 0.0
    return 18.0 if window_confidence == "high" else 10.0
