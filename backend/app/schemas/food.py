from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field, model_validator


FoodStatus = Literal["draft", "pending_review", "verified", "rejected", "archived"]


class FoodCreate(BaseModel):
    category_id: UUID
    name_en: str = Field(min_length=1, max_length=200)
    name_bn: str = Field(min_length=1, max_length=200)
    description_en: str | None = None
    description_bn: str | None = None
    scientific_name: str | None = None
    food_type: Literal["single_ingredient", "prepared_food", "mixed_dish", "beverage"]
    food_state: Literal["raw", "cooked", "dried", "fresh", "processed", "other"]
    cooking_method: str | None = None
    edible_portion_percentage: float | None = Field(default=None, gt=0, le=100)
    verification_status: Literal["draft", "pending_review"] = "draft"


class FoodUpdate(FoodCreate):
    pass


class FoodResponse(FoodCreate):
    id: UUID
    is_active: bool


class NutrientValueCreate(BaseModel):
    nutrient_id: UUID
    value_per_100g: float | None = Field(default=None, ge=0)
    data_source_id: UUID | None = None
    source_record_id: UUID | None = None
    data_quality: Literal["complete", "partial", "unreported"] = "unreported"
    verification_status: FoodStatus = "draft"


class ServingCreate(BaseModel):
    label_en: str
    label_bn: str
    unit: Literal["gram", "kilogram", "milliliter", "liter", "cup", "bowl", "piece", "slice", "spoon", "tablespoon", "teaspoon"]
    quantity: float = Field(gt=0)
    grams_equivalent: float | None = Field(default=None, gt=0)
    is_verified_weight: bool = False


class ImportPreview(BaseModel):
    new_records: int = 0
    updated_records: int = 0
    duplicate_records: int = 0
    invalid_records: int = 0
    missing_nutrition_records: int = 0
    rows: list[dict] = Field(default_factory=list)


class VerificationRequest(BaseModel):
    reviewer_notes: str | None = Field(default=None, max_length=2000)


class FoodSourceCreate(BaseModel):
    name: str
    provider: str
    reference_url: str | None = None
    license: str | None = None
    permitted_usage: str | None = None


class RecipeCreate(BaseModel):
    name_en: str
    name_bn: str
    preparation_method: str | None = None
    cooking_method: str | None = None
    yield_weight_g: float | None = Field(default=None, gt=0)
    servings: float | None = Field(default=None, gt=0)
    verification_status: Literal["draft", "pending_review"] = "draft"
