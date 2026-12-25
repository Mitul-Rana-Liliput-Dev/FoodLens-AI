from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field

MealType = Literal["breakfast", "lunch", "dinner", "snack"]
NutritionSource = Literal["verified_database", "missing_verified_data", "ai_estimate_unverified", "manual"]


class MealLogItemCreate(BaseModel):
    food_id: UUID | None = None
    recipe_id: UUID | None = None
    food_name_en: str = Field(min_length=1, max_length=200)
    food_name_bn: str | None = Field(default=None, max_length=200)
    serving_label: str | None = Field(default=None, max_length=120)
    grams: float = Field(gt=0, le=20000)
    calories_kcal: float = Field(default=0, ge=0)
    protein_g: float = Field(default=0, ge=0)
    carbs_g: float = Field(default=0, ge=0)
    fat_g: float = Field(default=0, ge=0)
    fiber_g: float = Field(default=0, ge=0)
    nutrition_source: NutritionSource = "manual"
    confidence: float | None = Field(default=None, ge=0.0, le=1.0)


class MealLogCreate(BaseModel):
    scan_id: UUID | None = None
    meal_type: MealType
    meal_date: date | None = None
    logged_at: datetime | None = None
    notes: str | None = Field(default=None, max_length=1000)
    items: list[MealLogItemCreate] = Field(min_length=1, max_length=30)


class MealLogUpdate(BaseModel):
    meal_type: MealType | None = None
    meal_date: date | None = None
    logged_at: datetime | None = None
    notes: str | None = Field(default=None, max_length=1000)
    items: list[MealLogItemCreate] | None = Field(default=None, min_length=1, max_length=30)


class DailyTargetsUpdate(BaseModel):
    daily_calorie_target: int = Field(ge=800, le=10000)
    protein_target_g: float | None = Field(default=None, ge=0, le=1000)
    carbs_target_g: float | None = Field(default=None, ge=0, le=1500)
    fat_target_g: float | None = Field(default=None, ge=0, le=500)
    fiber_target_g: float | None = Field(default=None, ge=0, le=200)
