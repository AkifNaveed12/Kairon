from fastapi import APIRouter

from app.modules.availability.router import router as availability_router
from app.modules.calendar.router import router as calendar_router
from app.modules.goals.router import router as goals_router
from app.modules.profile.router import router as profile_router
from app.modules.resources.router import router as resources_router
from app.modules.roadmaps.router import router as roadmaps_router
from app.modules.weekly_targets.router import router as weekly_targets_router

api_router = APIRouter(prefix="/api/v1")
for module_router in (
    profile_router,
    availability_router,
    calendar_router,
    goals_router,
    roadmaps_router,
    resources_router,
    weekly_targets_router,
):
    api_router.include_router(module_router)
