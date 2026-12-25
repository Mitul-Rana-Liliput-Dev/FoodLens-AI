from datetime import date
from typing import Any

ACTIVITY_MULTIPLIERS = {
    "sedentary": 1.2,
    "lightly_active": 1.375,
    "moderately_active": 1.55,
    "very_active": 1.725,
    "extra_active": 1.9,
}

GOAL_CALORIE_ADJUSTMENTS = {
    "maintain": 0,
    "healthy_eating": 0,
    "lose_gradually": -400,
    "gain_gradually": 350,
}


def _calculate_age(dob_raw: str | date | None) -> int | None:
    if not dob_raw:
        return None
    if isinstance(dob_raw, str):
        try:
            dob = date.fromisoformat(dob_raw[:10])
        except ValueError:
            return None
    else:
        dob = dob_raw
    today = date.today()
    return today.year - dob.year - ((today.month, today.day) < (dob.month, dob.day))


def compute_daily_targets(profile: dict[str, Any] | None, goal: dict[str, Any] | None) -> dict[str, Any]:
    profile = profile or {}
    goal = goal or {}

    if goal.get("daily_calorie_target"):
        calories = int(goal["daily_calorie_target"])
        return {
            "daily_calorie_target": calories,
            "protein_target_g": float(goal.get("protein_target_g") or round(calories * 0.25 / 4, 1)),
            "carbs_target_g": float(goal.get("carbs_target_g") or round(calories * 0.45 / 4, 1)),
            "fat_target_g": float(goal.get("fat_target_g") or round(calories * 0.30 / 9, 1)),
            "fiber_target_g": float(goal.get("fiber_target_g") or 28.0),
            "source": "user_custom",
            "is_personalized": True,
            "missing_profile_fields": [],
        }

    missing: list[str] = []
    weight = profile.get("current_weight_kg")
    height = profile.get("height_cm")
    age = _calculate_age(profile.get("date_of_birth"))
    gender = profile.get("gender")

    if not weight:
        missing.append("current_weight_kg")
    if not height:
        missing.append("height_cm")
    if age is None:
        missing.append("date_of_birth")

    if weight and height and age is not None:
        weight_f = float(weight)
        height_f = float(height)
        if gender == "male":
            bmr = 10 * weight_f + 6.25 * height_f - 5 * age + 5
        elif gender == "female":
            bmr = 10 * weight_f + 6.25 * height_f - 5 * age - 161
        else:
            bmr = 10 * weight_f + 6.25 * height_f - 5 * age - 78

        activity = goal.get("activity_level") or "moderately_active"
        tdee = bmr * ACTIVITY_MULTIPLIERS.get(activity, 1.55)
        dietary_goal = goal.get("dietary_goal") or "healthy_eating"
        adjustment = GOAL_CALORIE_ADJUSTMENTS.get(dietary_goal, 0)
        calories = max(1200, int(round(tdee + adjustment)))
        is_personalized = True
    else:
        dietary_goal = goal.get("dietary_goal") or "healthy_eating"
        calories = max(1200, 2000 + GOAL_CALORIE_ADJUSTMENTS.get(dietary_goal, 0))
        is_personalized = False

    return {
        "daily_calorie_target": calories,
        "protein_target_g": round(calories * 0.25 / 4, 1),
        "carbs_target_g": round(calories * 0.48 / 4, 1),
        "fat_target_g": round(calories * 0.27 / 9, 1),
        "fiber_target_g": 28.0,
        "source": "calculated_mifflin_st_jeor" if is_personalized else "default_baseline",
        "is_personalized": is_personalized,
        "missing_profile_fields": missing,
    }
