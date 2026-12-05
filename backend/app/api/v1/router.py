from fastapi import APIRouter

from app.modules.ai.router import router as ai_router
from app.modules.analytics.router import router as analytics_router
from app.modules.automation.router import router as automation_router
from app.modules.availability.router import router as availability_router
from app.modules.calendar.router import router as calendar_router
from app.modules.files.router import router as files_router
from app.modules.focus_sessions.router import router as focus_sessions_router
from app.modules.goals.router import router as goals_router
from app.modules.integrations.router import router as integrations_router
from app.modules.jobs.router import router as jobs_router
from app.modules.notifications.router import router as notifications_router
from app.modules.onboarding.router import router as onboarding_router
from app.modules.personalization.router import router as personalization_router
from app.modules.profile.router import router as profile_router
from app.modules.progress.router import router as progress_router
from app.modules.rescheduling.router import router as rescheduling_router
from app.modules.resources.router import router as resources_router
from app.modules.roadmaps.router import router as roadmaps_router
from app.modules.scheduling.router import router as scheduling_router
from app.modules.tasks.router import router as tasks_router
from app.modules.timetable_import.router import router as timetable_router
from app.modules.weekly_targets.router import router as weekly_targets_router

api_router = APIRouter(prefix="/api/v1")
for module_router in (
    profile_router,
    availability_router,
    calendar_router,
    files_router,
    timetable_router,
    goals_router,
    integrations_router,
    roadmaps_router,
    resources_router,
    weekly_targets_router,
    tasks_router,
    focus_sessions_router,
    progress_router,
    jobs_router,
    scheduling_router,
    rescheduling_router,
    onboarding_router,
    ai_router,
    automation_router,
    notifications_router,
    personalization_router,
    analytics_router,
):
    api_router.include_router(module_router)
