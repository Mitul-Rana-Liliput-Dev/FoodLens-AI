from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field


class VisionEstimatedMacros(BaseModel):
    calories_kcal: float = Field(default=0, ge=0)
    protein_g: float = Field(default=0, ge=0)
    carbs_g: float = Field(default=0, ge=0)
    fat_g: float = Field(default=0, ge=0)
    fiber_g: float = Field(default=0, ge=0)


class VisionFoodItem(BaseModel):
    name_en: str = Field(min_length=1, max_length=200)
    name_bn: str | None = Field(default=None, max_length=200)
    serving_label: str = Field(default="1 serving", max_length=120)
    estimated_grams: float = Field(gt=0, le=5000)
    confidence: float = Field(ge=0.0, le=1.0)
    uncertainty_note: str | None = None
    ingredients_suspected: list[str] = Field(default_factory=list)
    estimated_macros: VisionEstimatedMacros | None = None


class VisionRecognitionResult(BaseModel):
    food_detected: bool = True
    items: list[VisionFoodItem] = Field(default_factory=list)
    overall_confidence: float = Field(default=0.0, ge=0.0, le=1.0)
    notes: str | None = None


class NutritionValues(BaseModel):
    calories_kcal: float | None = None
    protein_g: float | None = None
    carbs_g: float | None = None
    fat_g: float | None = None
    fiber_g: float | None = None
    sugar_g: float | None = None
    sodium_mg: float | None = None


class AnalyzedFoodItem(BaseModel):
    food_id: UUID | None = None
    name_en: str
    name_bn: str | None = None
    serving_label: str
    estimated_grams: float
    confidence: float
    uncertainty_note: str | None = None
    ingredients_suspected: list[str] = Field(default_factory=list)
    nutrition: NutritionValues
    nutrition_source: Literal["verified_database", "missing_verified_data"]
    matched_food_name: str | None = None


class AllergyWarning(BaseModel):
    allergen: str
    matched_item: str
    message_en: str
    message_bn: str


class ScanAnalysisResponse(BaseModel):
    scan_id: UUID | None = None
    status: Literal["completed", "no_food_detected"]
    image_reference: str | None = None
    ai_provider: str
    ai_model: str | None = None
    overall_confidence: float
    items: list[AnalyzedFoodItem] = Field(default_factory=list)
    totals: NutritionValues
    allergy_warnings: list[AllergyWarning] = Field(default_factory=list)
    notes: str | None = None
    disclaimer_en: str
    disclaimer_bn: str
    created_at: datetime | None = None
