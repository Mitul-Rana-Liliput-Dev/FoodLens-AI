from typing import Any
from uuid import UUID

from app.core.supabase import SupabaseRepository
from app.schemas.scan import (
    AllergyWarning,
    AnalyzedFoodItem,
    NutritionValues,
    VisionFoodItem,
    VisionRecognitionResult,
)

NUTRIENT_CODE_TO_FIELD = {
    "ENERC_KCAL": "calories_kcal",
    "PROCNT": "protein_g",
    "CHOCDF": "carbs_g",
    "FAT": "fat_g",
    "FIBTG": "fiber_g",
    "SUGAR": "sugar_g",
    "NA": "sodium_mg",
}

NUTRITION_FIELDS = tuple(NUTRIENT_CODE_TO_FIELD.values())

DISCLAIMER_EN = (
    "AI recognition and portion sizes are estimates only and are not laboratory measurements or medical advice."
)
DISCLAIMER_BN = (
    "AI শনাক্তকরণ ও পরিমাণের হিসাব কেবল আনুমানিক ধারণা; এটি কোনো ল্যাবরেটরি পরিমাপ বা চিকিৎসা পরামর্শ নয়।"
)


async def _find_verified_food(repository: SupabaseRepository, item: VisionFoodItem) -> dict[str, Any] | None:
    terms = [term.strip() for term in (item.name_en, item.name_bn) if term and term.strip()]
    for term in terms:
        matches = await repository.list(
            "food_items",
            {
                "select": "id,name_en,name_bn",
                "verification_status": "eq.verified",
                "is_active": "eq.true",
                "or": f"(name_en.ilike.*{term}*,name_bn.ilike.*{term}*)",
                "limit": "1",
            },
        )
        if matches:
            return matches[0]
        aliases = await repository.list(
            "food_aliases",
            {
                "select": "food_id,alias",
                "alias": f"ilike.*{term}*",
                "limit": "1",
            },
        )
        if aliases:
            food = await repository.get_one("food_items", str(aliases[0]["food_id"]))
            if food and food.get("verification_status") == "verified" and food.get("is_active", True):
                return food
    return None


async def _calculate_verified_nutrition(
    repository: SupabaseRepository,
    food_id: str,
    grams: float,
) -> NutritionValues | None:
    rows = await repository.list(
        "food_nutrients",
        {
            "select": "value_per_100g,nutrients(nutrient_code)",
            "food_id": f"eq.{food_id}",
            "verification_status": "eq.verified",
        },
    )
    if not rows:
        return None
    factor = grams / 100.0
    values: dict[str, float | None] = {field: None for field in NUTRITION_FIELDS}
    has_any = False
    for row in rows:
        raw_value = row.get("value_per_100g")
        nutrient = row.get("nutrients") or {}
        code = nutrient.get("nutrient_code") if isinstance(nutrient, dict) else None
        field = NUTRIENT_CODE_TO_FIELD.get(code or "")
        if field and raw_value is not None:
            values[field] = round(float(raw_value) * factor, 2)
            has_any = True
    return NutritionValues(**values) if has_any else None


def detect_allergy_warnings(items: list[AnalyzedFoodItem], user_allergies: list[str]) -> list[AllergyWarning]:
    warnings: list[AllergyWarning] = []
    normalized_allergies = [a.strip() for a in user_allergies if a and a.strip()]
    if not normalized_allergies:
        return warnings

    for item in items:
        haystack = " ".join(
            [item.name_en, item.name_bn or "", *item.ingredients_suspected]
        ).lower()
        for allergen in normalized_allergies:
            if allergen.lower() in haystack:
                warnings.append(
                    AllergyWarning(
                        allergen=allergen,
                        matched_item=item.name_en,
                        message_en=f"Possible allergen '{allergen}' detected in {item.name_en}.",
                        message_bn=f"'{item.name_bn or item.name_en}' খাবারে '{allergen}' অ্যালার্জেন থাকতে পারে।",
                    )
                )
    return warnings


async def enrich_vision_result(
    repository: SupabaseRepository,
    vision: VisionRecognitionResult,
    user_allergies: list[str],
) -> tuple[list[AnalyzedFoodItem], NutritionValues, list[AllergyWarning]]:
    analyzed_items: list[AnalyzedFoodItem] = []
    totals: dict[str, float | None] = {field: None for field in NUTRITION_FIELDS}

    for item in vision.items:
        matched = await _find_verified_food(repository, item)
        nutrition: NutritionValues | None = None
        nutrition_source: str = "missing_verified_data"
        matched_food_id: UUID | None = None
        matched_food_name: str | None = None

        if matched:
            matched_food_id = UUID(str(matched["id"]))
            matched_food_name = matched.get("name_en")
            nutrition = await _calculate_verified_nutrition(repository, str(matched["id"]), item.estimated_grams)
            if nutrition is not None:
                nutrition_source = "verified_database"

        if nutrition is None:
            # Per policy: never fabricate nutrition values from AI estimates without verified DB data.
            # Missing nutrients remain None rather than being coerced to 0.0.
            nutrition = NutritionValues()

        for field in NUTRITION_FIELDS:
            item_value = getattr(nutrition, field)
            if item_value is not None:
                totals[field] = round((totals[field] or 0.0) + item_value, 2)

        analyzed_items.append(
            AnalyzedFoodItem(
                food_id=matched_food_id,
                name_en=item.name_en,
                name_bn=item.name_bn or (matched.get("name_bn") if matched else None),
                serving_label=item.serving_label,
                estimated_grams=item.estimated_grams,
                confidence=item.confidence,
                uncertainty_note=item.uncertainty_note,
                ingredients_suspected=item.ingredients_suspected,
                nutrition=nutrition,
                nutrition_source=nutrition_source,  # type: ignore[arg-type]
                matched_food_name=matched_food_name,
            )
        )

    warnings = detect_allergy_warnings(analyzed_items, user_allergies)
    return analyzed_items, NutritionValues(**totals), warnings
