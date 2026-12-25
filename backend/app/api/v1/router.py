from fastapi import APIRouter

from app.core.config import get_settings
from app.api.v1.auth import router as auth_router
from app.api.v1.profiles import router as profiles_router
from app.api.v1.foods import router as foods_router
from app.api.v1.feedback import router as feedback_router
from app.api.v1.scans import router as scans_router
from app.api.v1.meals import router as meals_router

router = APIRouter()
router.include_router(auth_router)
router.include_router(profiles_router)
router.include_router(foods_router)
router.include_router(feedback_router)
router.include_router(scans_router)
router.include_router(meals_router)


@router.get("/health", tags=["system"])
def health() -> dict[str, str]:
    """Return service status without claiming database or provider readiness."""
    settings = get_settings()
    return {"status": "ok", "service": settings.app_name, "environment": settings.app_env}
