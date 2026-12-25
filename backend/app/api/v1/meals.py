from datetime import date, timedelta
from typing import Any
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.core.auth import AuthenticatedUser, get_current_user
from app.core.supabase import SupabaseRepository, get_repository
from app.schemas.meals import DailyTargetsUpdate, MealLogCreate, MealLogUpdate
from app.services.goals import compute_daily_targets

router = APIRouter(prefix="/meals", tags=["meals"])


def _sum_nutrition(items: list[dict[str, Any]]) -> dict[str, float]:
    totals = {"calories_kcal": 0.0, "protein_g": 0.0, "carbs_g": 0.0, "fat_g": 0.0, "fiber_g": 0.0}
    for item in items:
        for key in totals:
            totals[key] = round(totals[key] + float(item.get(key) or 0), 2)
    return totals


@router.get("/targets")
async def get_daily_targets(
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict[str, Any]:
    profile = await repository.get_one("profiles", user.id)
    goal = await repository.get_user_one("user_goals", user.id)
    return compute_daily_targets(profile, goal)


@router.put("/targets")
async def update_daily_targets(
    payload: DailyTargetsUpdate,
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict[str, Any]:
    data = {"user_id": user.id, **payload.model_dump(exclude_none=True)}
    saved = await repository.upsert("user_goals", data, "user_id")
    profile = await repository.get_one("profiles", user.id)
    return compute_daily_targets(profile, saved)


@router.post("", status_code=status.HTTP_201_CREATED)
async def log_meal(
    payload: MealLogCreate,
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict[str, Any]:
    meal_date = (payload.meal_date or date.today()).isoformat()
    meal_payload: dict[str, Any] = {
        "user_id": user.id,
        "meal_type": payload.meal_type,
        "meal_date": meal_date,
    }
    if payload.scan_id is not None:
        meal_payload["scan_id"] = str(payload.scan_id)
    if payload.logged_at is not None:
        meal_payload["logged_at"] = payload.logged_at.isoformat()
    if payload.notes is not None:
        meal_payload["notes"] = payload.notes

    meal = await repository.upsert("meal_logs", meal_payload)
    meal_id = str(meal["id"])

    item_rows = [
        {
            "meal_log_id": meal_id,
            "user_id": user.id,
            **item.model_dump(mode="json", exclude_none=True),
        }
        for item in payload.items
    ]
    saved_items = await repository.upsert("meal_log_items", item_rows)
    if not isinstance(saved_items, list):
        saved_items = [saved_items]

    return {
        **meal,
        "items": saved_items,
        "totals": _sum_nutrition(saved_items),
    }


@router.get("")
async def list_meals_for_date(
    meal_date: date | None = Query(default=None, alias="date"),
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict[str, Any]:
    target_date = (meal_date or date.today()).isoformat()
    meals = await repository.list(
        "meal_logs",
        {
            "user_id": f"eq.{user.id}",
            "meal_date": f"eq.{target_date}",
            "select": "*,meal_log_items(*)",
            "order": "logged_at.asc",
        },
    )
    all_items: list[dict[str, Any]] = []
    for meal in meals:
        items = meal.get("meal_log_items") or []
        meal["items"] = items
        meal["totals"] = _sum_nutrition(items)
        all_items.extend(items)

    profile = await repository.get_one("profiles", user.id)
    goal = await repository.get_user_one("user_goals", user.id)
    targets = compute_daily_targets(profile, goal)
    totals = _sum_nutrition(all_items)
    remaining = {
        "calories_kcal": round(targets["daily_calorie_target"] - totals["calories_kcal"], 2),
        "protein_g": round(targets["protein_target_g"] - totals["protein_g"], 2),
        "carbs_g": round(targets["carbs_target_g"] - totals["carbs_g"], 2),
        "fat_g": round(targets["fat_target_g"] - totals["fat_g"], 2),
        "fiber_g": round(targets["fiber_target_g"] - totals["fiber_g"], 2),
    }
    return {
        "date": target_date,
        "meals": meals,
        "totals": totals,
        "targets": targets,
        "remaining": remaining,
    }


@router.get("/summary")
async def meal_summary(
    days: int = Query(default=7, ge=1, le=90),
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict[str, Any]:
    start_date = (date.today() - timedelta(days=days - 1)).isoformat()
    meals = await repository.list(
        "meal_logs",
        {
            "user_id": f"eq.{user.id}",
            "meal_date": f"gte.{start_date}",
            "select": "meal_date,meal_log_items(calories_kcal,protein_g,carbs_g,fat_g,fiber_g)",
            "order": "meal_date.asc",
        },
    )
    by_day: dict[str, list[dict[str, Any]]] = {}
    for meal in meals:
        day_key = str(meal.get("meal_date"))
        by_day.setdefault(day_key, []).extend(meal.get("meal_log_items") or [])

    daily = [
        {"date": day_key, **_sum_nutrition(items)}
        for day_key, items in sorted(by_day.items())
    ]
    return {"days": days, "start_date": start_date, "daily": daily}


@router.put("/{meal_id}")
@router.patch("/{meal_id}")
async def update_meal(
    meal_id: UUID,
    payload: MealLogUpdate,
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict[str, Any]:
    existing_rows = await repository.list(
        "meal_logs",
        {"id": f"eq.{meal_id}", "user_id": f"eq.{user.id}", "select": "*,meal_log_items(*)", "limit": "1"},
    )
    if not existing_rows:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Meal log not found")
    existing = existing_rows[0]

    meal_update: dict[str, Any] = {"id": str(meal_id), "user_id": user.id}
    if payload.meal_type is not None:
        meal_update["meal_type"] = payload.meal_type
    if payload.meal_date is not None:
        meal_update["meal_date"] = payload.meal_date.isoformat()
    if payload.logged_at is not None:
        meal_update["logged_at"] = payload.logged_at.isoformat()
    if payload.notes is not None:
        meal_update["notes"] = payload.notes

    updated_meal = await repository.upsert("meal_logs", meal_update) if len(meal_update) > 2 else existing

    if payload.items is not None:
        await repository.delete_where(
            "meal_log_items",
            {"meal_log_id": f"eq.{meal_id}", "user_id": f"eq.{user.id}"},
        )
        item_rows = [
            {
                "meal_log_id": str(meal_id),
                "user_id": user.id,
                **item.model_dump(mode="json", exclude_none=True),
            }
            for item in payload.items
        ]
        saved_items = await repository.upsert("meal_log_items", item_rows)
        if not isinstance(saved_items, list):
            saved_items = [saved_items]
    else:
        saved_items = existing.get("meal_log_items") or []

    return {
        **updated_meal,
        "items": saved_items,
        "totals": _sum_nutrition(saved_items),
    }


@router.delete("/{meal_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_meal(
    meal_id: UUID,
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> None:
    existing = await repository.list(
        "meal_logs",
        {"id": f"eq.{meal_id}", "user_id": f"eq.{user.id}", "select": "id", "limit": "1"},
    )
    if not existing:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Meal log not found")
    await repository.delete("meal_logs", str(meal_id))
