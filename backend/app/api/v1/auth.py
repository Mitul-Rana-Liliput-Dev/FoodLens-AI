from fastapi import APIRouter, Depends, status

from app.core.auth import AuthenticatedUser, get_current_user
from app.core.config import Settings, get_settings
from app.core.permissions import require_admin
from app.core.supabase import SupabaseRepository, get_repository

router = APIRouter(prefix="/auth", tags=["authentication"])


@router.get("/me")
async def auth_me(user: AuthenticatedUser = Depends(get_current_user)) -> dict[str, str | None]:
    return {"id": user.id, "email": user.email}


@router.get("/admin/me")
async def admin_me(user: AuthenticatedUser = Depends(require_admin)) -> dict[str, str | None]:
    return {"id": user.id, "email": user.email}


@router.delete("/me", status_code=status.HTTP_204_NO_CONTENT)
async def delete_my_account(
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
    settings: Settings = Depends(get_settings),
) -> None:
    """Delete the authenticated user's account and cascaded personal data."""
    await repository.delete_auth_user(settings, user.id)
