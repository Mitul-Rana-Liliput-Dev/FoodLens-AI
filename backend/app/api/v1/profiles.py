from fastapi import APIRouter, Depends

from app.core.auth import AuthenticatedUser, get_current_user
from app.core.supabase import SupabaseRepository, get_repository
from app.schemas.profile import (
    AllergiesUpdate,
    GoalUpdate,
    OnboardingRequest,
    PreferencesUpdate,
    ProfileUpdate,
)

router = APIRouter(prefix="/profiles", tags=["profiles"])


async def _profile(repository: SupabaseRepository, user: AuthenticatedUser) -> dict:
    return await repository.get_one("profiles", user.id) or {"id": user.id, "role": "user"}


@router.get("/me")
async def get_profile(
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict:
    return await _profile(repository, user)


@router.put("/me")
async def update_profile(
    payload: ProfileUpdate,
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict:
    return await repository.upsert("profiles", {"id": user.id, **payload.model_dump(exclude_unset=True)})


@router.post("/complete-onboarding")
async def complete_onboarding(
    payload: OnboardingRequest,
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict:
    profile = await repository.upsert("profiles", {"id": user.id, **payload.model_dump(exclude={"goal", "preferences", "allergies"})})
    await repository.upsert("user_goals", {"user_id": user.id, **payload.goal.model_dump(exclude={"consent_given"})}, "user_id")
    await repository.upsert("user_preferences", {"user_id": user.id, **payload.preferences.model_dump()}, "user_id")
    await repository.upsert("user_allergies", {"user_id": user.id, **payload.allergies.model_dump()}, "user_id")
    if payload.goal.consent_given:
        await repository.upsert(
            "user_consents",
            {"user_id": user.id, "consent_type": "health_data", "granted": True},
            "user_id,consent_type",
        )
    return profile


@router.get("/preferences")
async def get_preferences(repository: SupabaseRepository = Depends(get_repository), user: AuthenticatedUser = Depends(get_current_user)) -> dict:
    return await repository.get_user_one("user_preferences", user.id) or {"user_id": user.id, "dietary_preference": None, "food_preferences": []}


@router.put("/preferences")
async def update_preferences(payload: PreferencesUpdate, repository: SupabaseRepository = Depends(get_repository), user: AuthenticatedUser = Depends(get_current_user)) -> dict:
    return await repository.upsert("user_preferences", {"user_id": user.id, **payload.model_dump()})


@router.get("/allergies")
async def get_allergies(repository: SupabaseRepository = Depends(get_repository), user: AuthenticatedUser = Depends(get_current_user)) -> dict:
    return await repository.get_user_one("user_allergies", user.id) or {"user_id": user.id, "allergies": []}


@router.put("/allergies")
async def update_allergies(payload: AllergiesUpdate, repository: SupabaseRepository = Depends(get_repository), user: AuthenticatedUser = Depends(get_current_user)) -> dict:
    return await repository.upsert("user_allergies", {"user_id": user.id, **payload.model_dump()})
