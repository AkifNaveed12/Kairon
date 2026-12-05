from datetime import date, datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict


class DailyMetricOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    metric_date: date
    planned_minutes: int
    actual_minutes: int
    available_minutes: int
    completed_sessions: int
    missed_sessions: int
    rescheduled_sessions: int


class GoalProgressMetricOut(BaseModel):
    goal_id: UUID
    title: str
    status: str
    completed_tasks: int
    total_tasks: int
    completion_rate: float


class AnalyticsOverviewOut(BaseModel):
    start_date: date
    end_date: date
    timezone: str
    planned_minutes: int
    actual_minutes: int
    available_minutes: int
    completion_rate: float
    schedule_adherence: float
    utilization_rate: float
    completed_sessions: int
    missed_sessions: int
    rescheduled_sessions: int
    actual_minutes_trend_percent: float | None = None
    daily: list[DailyMetricOut]
    goals: list[GoalProgressMetricOut]


class DashboardScheduleItemOut(BaseModel):
    id: UUID
    task_id: UUID | None = None
    title: str
    start_at: datetime
    end_at: datetime
    status: str
    is_locked: bool


class DashboardTaskOut(BaseModel):
    id: UUID
    title: str
    priority: str
    status: str
    remaining_minutes: int
    deadline: datetime | None = None


class DashboardNotificationOut(BaseModel):
    id: UUID
    category: str
    title: str
    deep_link: str | None = None
    read: bool
    created_at: datetime


class DashboardOut(BaseModel):
    date: date
    timezone: str
    schedule: list[DashboardScheduleItemOut]
    next_tasks: list[DashboardTaskOut]
    active_goals: list[GoalProgressMetricOut]
    weekly_targets: list[dict[str, object]]
    progress: AnalyticsOverviewOut
    notifications: list[DashboardNotificationOut]


class AnalyticsRefreshOut(BaseModel):
    status: str
    days_updated: int
    job_id: UUID | None = None
