import csv
import io
import json
from uuid import UUID

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile, status

from app.core.auth import AuthenticatedUser, get_current_user
from app.core.config import Settings, get_settings
from app.core.permissions import require_admin
from app.core.supabase import SupabaseRepository, get_public_repository, get_repository
from app.schemas.food import FoodCreate, FoodSourceCreate, FoodUpdate, ImportPreview, NutrientValueCreate, RecipeCreate, ServingCreate, VerificationRequest
from app.services.usda import USDAFoodDataService

router = APIRouter(tags=["foods"])


@router.get("/foods/categories")
async def categories(repository: SupabaseRepository = Depends(get_public_repository)) -> list[dict]:
    return await repository.list("food_categories", {"select": "*", "order": "name_en.asc"})


@router.get("/foods")
async def foods(
    search: str | None = None,
    category_id: UUID | None = None,
    food_state: str | None = None,
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=100),
    repository: SupabaseRepository = Depends(get_public_repository),
) -> dict:
    params = {
        "select": "*,food_categories(name_en,name_bn)",
        "verification_status": "eq.verified",
        "is_active": "eq.true",
        "order": "name_en.asc",
        "limit": str(page_size),
        "offset": str((page - 1) * page_size),
    }
    if category_id:
        params["category_id"] = f"eq.{category_id}"
    if food_state:
        params["food_state"] = f"eq.{food_state}"
    if search:
        params["or"] = f"(name_en.ilike.*{search}*,name_bn.ilike.*{search}*)"
    records = await repository.list("food_items", params)
    return {"items": records, "page": page, "page_size": page_size}


@router.get("/foods/search")
async def search_foods(
    q: str = Query(min_length=1),
    repository: SupabaseRepository = Depends(get_public_repository),
) -> list[dict]:
    params = {
        "select": "id,name_en,name_bn,food_state,food_type",
        "verification_status": "eq.verified",
        "is_active": "eq.true",
        "or": f"(name_en.ilike.*{q}*,name_bn.ilike.*{q}*)",
        "limit": "20",
    }
    records = await repository.list("food_items", params)
    aliases = await repository.list("food_aliases", {"select": "food_id,alias", "alias": f"ilike.*{q}*", "limit": "20"})
    return {"items": records, "aliases": aliases}


@router.get("/foods/{food_id}")
async def food(food_id: UUID, repository: SupabaseRepository = Depends(get_public_repository)) -> dict:
    record = await repository.get_one("food_items", str(food_id))
    if not record or record.get("verification_status") != "verified":
        raise HTTPException(status_code=404, detail="Food not found")
    return record


@router.get("/foods/{food_id}/nutrients")
async def food_nutrients(food_id: UUID, repository: SupabaseRepository = Depends(get_public_repository)) -> list[dict]:
    return await repository.list("food_nutrients", {"food_id": f"eq.{food_id}", "verification_status": "eq.verified", "select": "*"})


@router.get("/foods/{food_id}/servings")
async def food_servings(food_id: UUID, repository: SupabaseRepository = Depends(get_public_repository)) -> list[dict]:
    return await repository.list("food_serving_sizes", {"food_id": f"eq.{food_id}", "select": "*"})


@router.get("/foods/{food_id}/details")
async def food_details(food_id: UUID, repository: SupabaseRepository = Depends(get_public_repository)) -> dict:
    record = await repository.get_one("food_items", str(food_id))
    if not record or record.get("verification_status") != "verified":
        raise HTTPException(status_code=404, detail="Food not found")
    nutrients = await repository.list(
        "food_nutrients",
        {
            "food_id": f"eq.{food_id}",
            "verification_status": "eq.verified",
            "select": "id,value_per_100g,edible_weight_basis,data_quality,nutrients(id,nutrient_code,name_en,name_bn,unit)",
        },
    )
    servings = await repository.list("food_serving_sizes", {"food_id": f"eq.{food_id}", "select": "*"})
    aliases = await repository.list("food_aliases", {"food_id": f"eq.{food_id}", "select": "alias,language"})
    return {**record, "nutrients": nutrients, "servings": servings, "aliases": aliases}


@router.get("/recipes")
async def recipes(repository: SupabaseRepository = Depends(get_public_repository)) -> list[dict]:
    return await repository.list("recipes", {"verification_status": "eq.verified", "select": "*", "order": "name_en.asc"})


@router.get("/recipes/search")
async def search_recipes(q: str = Query(min_length=1), repository: SupabaseRepository = Depends(get_public_repository)) -> list[dict]:
    return await repository.list("recipes", {"verification_status": "eq.verified", "or": f"(name_en.ilike.*{q}*,name_bn.ilike.*{q}*)", "limit": "20"})


@router.get("/recipes/{recipe_id}")
async def recipe(recipe_id: UUID, repository: SupabaseRepository = Depends(get_public_repository)) -> dict:
    record = await repository.get_one("recipes", str(recipe_id))
    if not record or record.get("verification_status") != "verified":
        raise HTTPException(status_code=404, detail="Recipe not found")
    return record


@router.get("/admin/foods")
async def admin_foods(
    status_filter: str | None = Query(default=None, alias="status"),
    repository: SupabaseRepository = Depends(get_repository),
    _: AuthenticatedUser = Depends(require_admin),
) -> list[dict]:
    params = {"select": "*", "order": "updated_at.desc"}
    if status_filter:
        params["verification_status"] = f"eq.{status_filter}"
    return await repository.list("food_items", params)


@router.post("/admin/foods", status_code=status.HTTP_201_CREATED)
async def create_food(
    payload: FoodCreate,
    user: AuthenticatedUser = Depends(require_admin),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict:
    return await repository.upsert("food_items", {**payload.model_dump(mode="json"), "created_by": user.id, "updated_by": user.id})


@router.put("/admin/foods/{food_id}")
async def update_food(
    food_id: UUID,
    payload: FoodUpdate,
    user: AuthenticatedUser = Depends(require_admin),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict:
    return await repository.upsert("food_items", {"id": str(food_id), **payload.model_dump(mode="json"), "updated_by": user.id})


@router.delete("/admin/foods/{food_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_food(food_id: UUID, _: AuthenticatedUser = Depends(require_admin), repository: SupabaseRepository = Depends(get_repository)) -> None:
    await repository.delete("food_items", str(food_id))


@router.post("/admin/foods/{food_id}/verify")
async def verify_food(food_id: UUID, payload: VerificationRequest, user: AuthenticatedUser = Depends(require_admin), repository: SupabaseRepository = Depends(get_repository)) -> dict:
    updated = await repository.upsert("food_items", {"id": str(food_id), "verification_status": "verified", "verified_by": user.id})
    await repository.upsert("food_review_history", {"food_id": str(food_id), "reviewer_id": user.id, "new_status": "verified", "reviewer_notes": payload.reviewer_notes})
    return updated


@router.post("/admin/foods/{food_id}/reject")
async def reject_food(food_id: UUID, payload: VerificationRequest, user: AuthenticatedUser = Depends(require_admin), repository: SupabaseRepository = Depends(get_repository)) -> dict:
    updated = await repository.upsert("food_items", {"id": str(food_id), "verification_status": "rejected"})
    await repository.upsert("food_review_history", {"food_id": str(food_id), "reviewer_id": user.id, "new_status": "rejected", "reviewer_notes": payload.reviewer_notes})
    return updated


@router.post("/admin/foods/{food_id}/nutrients", status_code=status.HTTP_201_CREATED)
async def add_nutrient(food_id: UUID, payload: NutrientValueCreate, _: AuthenticatedUser = Depends(require_admin), repository: SupabaseRepository = Depends(get_repository)) -> dict:
    return await repository.upsert("food_nutrients", {"food_id": str(food_id), **payload.model_dump(mode="json")}, "food_id,nutrient_id")


@router.post("/admin/foods/{food_id}/servings", status_code=status.HTTP_201_CREATED)
async def add_serving(food_id: UUID, payload: ServingCreate, _: AuthenticatedUser = Depends(require_admin), repository: SupabaseRepository = Depends(get_repository)) -> dict:
    return await repository.upsert("food_serving_sizes", {"food_id": str(food_id), **payload.model_dump(mode="json")})


@router.get("/admin/food-sources")
async def admin_sources(_: AuthenticatedUser = Depends(require_admin), repository: SupabaseRepository = Depends(get_repository)) -> list[dict]:
    return await repository.list("food_data_sources", {"select": "*", "order": "name.asc"})


@router.post("/admin/food-sources", status_code=status.HTTP_201_CREATED)
async def create_source(payload: FoodSourceCreate, _: AuthenticatedUser = Depends(require_admin), repository: SupabaseRepository = Depends(get_repository)) -> dict:
    return await repository.upsert("food_data_sources", payload.model_dump(mode="json"))


@router.get("/admin/nutrients")
async def admin_nutrients(_: AuthenticatedUser = Depends(require_admin), repository: SupabaseRepository = Depends(get_repository)) -> list[dict]:
    return await repository.list("nutrients", {"select": "*", "order": "name_en.asc"})


@router.get("/admin/recipes")
async def admin_recipes(_: AuthenticatedUser = Depends(require_admin), repository: SupabaseRepository = Depends(get_repository)) -> list[dict]:
    return await repository.list("recipes", {"select": "*", "order": "updated_at.desc"})


@router.post("/admin/recipes", status_code=status.HTTP_201_CREATED)
async def create_recipe(payload: RecipeCreate, user: AuthenticatedUser = Depends(require_admin), repository: SupabaseRepository = Depends(get_repository)) -> dict:
    return await repository.upsert("recipes", {**payload.model_dump(mode="json"), "created_by": user.id})


@router.put("/admin/recipes/{recipe_id}")
async def update_recipe(recipe_id: UUID, payload: RecipeCreate, user: AuthenticatedUser = Depends(require_admin), repository: SupabaseRepository = Depends(get_repository)) -> dict:
    return await repository.upsert("recipes", {"id": str(recipe_id), **payload.model_dump(mode="json"), "updated_by": user.id})


@router.post("/admin/foods/import")
async def import_foods(
    file: UploadFile = File(...),
    user: AuthenticatedUser = Depends(require_admin),
    repository: SupabaseRepository = Depends(get_repository),
) -> ImportPreview:
    filename = (file.filename or "").lower()
    if not filename.endswith((".csv", ".json")):
        raise HTTPException(status_code=415, detail="Only CSV and JSON files are supported")
    raw = await file.read()
    try:
        if filename.endswith(".json"):
            rows = json.loads(raw.decode("utf-8"))
        else:
            rows = list(csv.DictReader(io.StringIO(raw.decode("utf-8-sig"))))
        if not isinstance(rows, list):
            raise ValueError("JSON root must be an array")
    except (UnicodeDecodeError, json.JSONDecodeError, ValueError) as exc:
        raise HTTPException(status_code=422, detail=f"Invalid import file: {exc}") from exc
    required = {"name_en", "name_bn", "category_id", "food_type", "food_state"}
    invalid = [row for row in rows if not required.issubset(row)]
    preview = ImportPreview(
        new_records=len(rows) - len(invalid),
        invalid_records=len(invalid),
        missing_nutrition_records=sum("nutrients" not in row for row in rows if isinstance(row, dict)),
        rows=invalid[:20],
    )
    await repository.upsert("food_import_jobs", {"uploaded_by": user.id, "file_name": file.filename or "upload", "file_format": "json" if filename.endswith(".json") else "csv", "preview": preview.model_dump(mode="json")})
    return preview


@router.post("/admin/foods/import/commit")
async def commit_import_foods(
    file: UploadFile = File(...),
    user: AuthenticatedUser = Depends(require_admin),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict:
    filename = (file.filename or "").lower()
    if not filename.endswith((".csv", ".json")):
        raise HTTPException(status_code=415, detail="Only CSV and JSON files are supported")
    raw = await file.read()
    try:
        if filename.endswith(".json"):
            rows = json.loads(raw.decode("utf-8"))
        else:
            rows = list(csv.DictReader(io.StringIO(raw.decode("utf-8-sig"))))
        if not isinstance(rows, list):
            raise ValueError("JSON root must be an array")
    except (UnicodeDecodeError, json.JSONDecodeError, ValueError) as exc:
        raise HTTPException(status_code=422, detail=f"Invalid import file: {exc}") from exc

    categories = await repository.list("food_categories", {"select": "id,name_en"})
    category_by_name = {cat["name_en"].strip().lower(): cat["id"] for cat in categories if cat.get("name_en")}
    nutrients = await repository.list("nutrients", {"select": "id,nutrient_code"})
    nutrient_by_code = {n["nutrient_code"]: n["id"] for n in nutrients if n.get("nutrient_code")}

    imported = 0
    errors: list[dict] = []
    for index, row in enumerate(rows):
        if not isinstance(row, dict):
            errors.append({"row": index, "error": "Row must be an object"})
            continue
        category_id = row.get("category_id") or category_by_name.get(str(row.get("category_name", "")).strip().lower())
        if not category_id or not row.get("name_en") or not row.get("name_bn") or not row.get("food_type") or not row.get("food_state"):
            errors.append({"row": index, "error": "Missing required food fields or unknown category"})
            continue
        food_payload = {
            "category_id": category_id,
            "name_en": str(row["name_en"]).strip(),
            "name_bn": str(row["name_bn"]).strip(),
            "description_en": row.get("description_en"),
            "description_bn": row.get("description_bn"),
            "food_type": row["food_type"],
            "food_state": row["food_state"],
            "cooking_method": row.get("cooking_method"),
            "verification_status": row.get("verification_status") if row.get("verification_status") in {"draft", "pending_review"} else "pending_review",
            "created_by": user.id,
            "updated_by": user.id,
        }
        saved_food = await repository.upsert("food_items", food_payload, "name_en,food_state,cooking_method")
        food_id = saved_food.get("id")
        if food_id:
            for alias in row.get("aliases") or []:
                if isinstance(alias, dict) and alias.get("alias"):
                    text = str(alias["alias"]).strip()
                    await repository.upsert(
                        "food_aliases",
                        {
                            "food_id": food_id,
                            "alias": text,
                            "language": alias.get("language", "en"),
                            "normalized_alias": text.lower(),
                        },
                        "food_id,normalized_alias",
                    )
            for serving in row.get("servings") or []:
                if isinstance(serving, dict) and serving.get("label_en") and serving.get("unit"):
                    await repository.upsert(
                        "food_serving_sizes",
                        {
                            "food_id": food_id,
                            "label_en": serving["label_en"],
                            "label_bn": serving.get("label_bn") or serving["label_en"],
                            "unit": serving["unit"],
                            "quantity": serving.get("quantity", 1),
                            "grams_equivalent": serving.get("grams_equivalent"),
                            "is_verified_weight": bool(serving.get("is_verified_weight", False)),
                        },
                        "food_id,label_en,quantity,unit",
                    )
            nutrient_map = row.get("nutrients") or {}
            if isinstance(nutrient_map, dict):
                for code, val in nutrient_map.items():
                    nutrient_id = nutrient_by_code.get(code)
                    if nutrient_id and val is not None:
                        await repository.upsert(
                            "food_nutrients",
                            {
                                "food_id": food_id,
                                "nutrient_id": nutrient_id,
                                "value_per_100g": val,
                                "data_quality": "partial",
                                "verification_status": "pending_review",
                            },
                            "food_id,nutrient_id",
                        )
        imported += 1

    await repository.upsert(
        "food_import_jobs",
        {
            "uploaded_by": user.id,
            "file_name": file.filename or "upload",
            "file_format": "json" if filename.endswith(".json") else "csv",
            "status": "approved" if imported > 0 else "failed",
            "preview": {"imported": imported, "errors": errors[:20]},
        },
    )
    return {"imported": imported, "failed": len(errors), "errors": errors[:20]}


@router.get("/admin/foods/usda/search")
async def admin_usda_search(
    q: str = Query(min_length=1),
    page_size: int = Query(default=15, ge=1, le=50),
    _: AuthenticatedUser = Depends(require_admin),
    settings: Settings = Depends(get_settings),
) -> dict:
    service = USDAFoodDataService(settings)
    try:
        return await service.search(q, page_size=page_size)
    except RuntimeError as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc


@router.post("/admin/foods/usda/import/{fdc_id}", status_code=status.HTTP_201_CREATED)
async def admin_usda_import(
    fdc_id: str,
    category_id: UUID,
    name_bn: str = Query(min_length=1),
    user: AuthenticatedUser = Depends(require_admin),
    repository: SupabaseRepository = Depends(get_repository),
    settings: Settings = Depends(get_settings),
) -> dict:
    service = USDAFoodDataService(settings)
    try:
        usda_food = await service.get_food(fdc_id)
    except RuntimeError as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc

    source = await repository.upsert(
        "food_data_sources",
        {
            "name": "USDA FoodData Central",
            "provider": "USDA ARS",
            "reference_url": "https://fdc.nal.usda.gov/",
            "license": "CC0 1.0 Public Domain",
            "permitted_usage": "Commercial and research nutrition composition lookup",
        },
        "name",
    )
    source_id = source.get("id")
    source_record = await repository.upsert(
        "food_source_records",
        {
            "data_source_id": source_id,
            "source_record_id": str(fdc_id),
            "original_name": usda_food.get("description"),
            "original_values": usda_food,
        },
        "data_source_id,source_record_id",
    )
    food = await repository.upsert(
        "food_items",
        {
            "category_id": str(category_id),
            "name_en": usda_food.get("description") or f"USDA {fdc_id}",
            "name_bn": name_bn,
            "food_type": "single_ingredient",
            "food_state": "raw",
            "verification_status": "pending_review",
            "created_by": user.id,
            "updated_by": user.id,
        },
        "name_en,food_state,cooking_method",
    )

    usda_number_to_code = {
        "208": "ENERC_KCAL",
        "1008": "ENERC_KCAL",
        "203": "PROCNT",
        "1003": "PROCNT",
        "205": "CHOCDF",
        "1005": "CHOCDF",
        "204": "FAT",
        "1004": "FAT",
        "291": "FIBTG",
        "1079": "FIBTG",
        "269": "SUGAR",
        "2000": "SUGAR",
        "307": "NA",
        "1093": "NA",
    }
    nutrients = await repository.list("nutrients", {"select": "id,nutrient_code"})
    nutrient_by_code = {n["nutrient_code"]: n["id"] for n in nutrients if n.get("nutrient_code")}

    food_id = food.get("id")
    for item in usda_food.get("foodNutrients") or []:
        nutrient_meta = item.get("nutrient") or {}
        number = str(nutrient_meta.get("number") or "")
        code = usda_number_to_code.get(number)
        nutrient_id = nutrient_by_code.get(code or "")
        amount = item.get("amount")
        if food_id and nutrient_id and amount is not None:
            await repository.upsert(
                "food_nutrients",
                {
                    "food_id": food_id,
                    "nutrient_id": nutrient_id,
                    "value_per_100g": amount,
                    "data_source_id": source_id,
                    "source_record_id": source_record.get("id"),
                    "data_quality": "complete",
                    "verification_status": "pending_review",
                },
                "food_id,nutrient_id",
            )
    return food
