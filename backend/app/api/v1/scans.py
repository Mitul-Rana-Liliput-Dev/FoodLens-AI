from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile, status

from app.core.auth import AuthenticatedUser, get_current_user
from app.core.config import Settings, get_settings
from app.core.supabase import SupabaseRepository, get_repository
from app.schemas.scan import NutritionValues, ScanAnalysisResponse
from app.services.nutrition import DISCLAIMER_BN, DISCLAIMER_EN, enrich_vision_result
from app.services.vision import get_vision_provider

router = APIRouter(prefix="/scans", tags=["scans"])

ALLOWED_IMAGE_TYPES = {
    "image/png": "png",
    "image/jpeg": "jpg",
    "image/webp": "webp",
}


@router.post("/analyze", response_model=ScanAnalysisResponse, status_code=status.HTTP_201_CREATED)
async def analyze_food_image(
    file: UploadFile = File(...),
    save_image: bool = Form(default=True),
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
    settings: Settings = Depends(get_settings),
) -> ScanAnalysisResponse:
    if file.content_type not in ALLOWED_IMAGE_TYPES:
        raise HTTPException(
            status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            detail="Only PNG, JPEG, and WebP meal images are supported",
        )
    content = await file.read()
    if not content:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Image file is empty")
    if len(content) > settings.max_scan_image_bytes:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail="Meal image exceeds maximum allowed size",
        )

    vision_provider = get_vision_provider(settings)

    image_reference: str | None = None
    if save_image:
        ext = ALLOWED_IMAGE_TYPES[file.content_type]
        path = f"{user.id}/{uuid4()}.{ext}"
        image_reference = await repository.upload_storage("meal-images", path, content, file.content_type)

    vision_result = await vision_provider.analyze_image(content, file.content_type)
    allergy_row = await repository.get_user_one("user_allergies", user.id)
    user_allergies = allergy_row.get("allergies", []) if allergy_row else []

    if not vision_result.food_detected or not vision_result.items:
        empty_totals = NutritionValues()
        saved = await repository.upsert(
            "food_scans",
            {
                "user_id": user.id,
                "image_reference": image_reference,
                "ai_provider": vision_provider.provider_name,
                "ai_model": vision_provider.model,
                "status": "no_food_detected",
                "recognized_items": [],
                "nutrition_summary": empty_totals.model_dump(mode="json"),
                "allergy_warnings": [],
                "overall_confidence": 0.0,
                "notes": vision_result.notes,
            },
        )
        return ScanAnalysisResponse(
            scan_id=UUID(str(saved["id"])) if saved.get("id") else None,
            status="no_food_detected",
            image_reference=image_reference,
            ai_provider=vision_provider.provider_name,
            ai_model=vision_provider.model,
            overall_confidence=0.0,
            items=[],
            totals=empty_totals,
            allergy_warnings=[],
            notes=vision_result.notes or "No food or beverage detected in the image.",
            disclaimer_en=DISCLAIMER_EN,
            disclaimer_bn=DISCLAIMER_BN,
            created_at=saved.get("created_at"),
        )

    analyzed_items, totals, allergy_warnings = await enrich_vision_result(
        repository=repository,
        vision=vision_result,
        user_allergies=user_allergies,
    )
    saved = await repository.upsert(
        "food_scans",
        {
            "user_id": user.id,
            "image_reference": image_reference,
            "ai_provider": vision_provider.provider_name,
            "ai_model": vision_provider.model,
            "status": "completed",
            "recognized_items": [item.model_dump(mode="json") for item in analyzed_items],
            "nutrition_summary": totals.model_dump(mode="json"),
            "allergy_warnings": [warning.model_dump(mode="json") for warning in allergy_warnings],
            "overall_confidence": vision_result.overall_confidence,
            "notes": vision_result.notes,
        },
    )

    return ScanAnalysisResponse(
        scan_id=UUID(str(saved["id"])) if saved.get("id") else None,
        status="completed",
        image_reference=image_reference,
        ai_provider=vision_provider.provider_name,
        ai_model=vision_provider.model,
        overall_confidence=vision_result.overall_confidence,
        items=analyzed_items,
        totals=totals,
        allergy_warnings=allergy_warnings,
        notes=vision_result.notes,
        disclaimer_en=DISCLAIMER_EN,
        disclaimer_bn=DISCLAIMER_BN,
        created_at=saved.get("created_at"),
    )


@router.get("")
async def list_scans(
    limit: int = Query(default=25, ge=1, le=100),
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> list[dict]:
    return await repository.list(
        "food_scans",
        {
            "user_id": f"eq.{user.id}",
            "select": "*",
            "order": "created_at.desc",
            "limit": str(limit),
        },
    )


@router.get("/{scan_id}")
async def get_scan(
    scan_id: UUID,
    user: AuthenticatedUser = Depends(get_current_user),
    repository: SupabaseRepository = Depends(get_repository),
) -> dict:
    records = await repository.list(
        "food_scans",
        {"id": f"eq.{scan_id}", "user_id": f"eq.{user.id}", "select": "*", "limit": "1"},
    )
    if not records:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Scan not found")
    return records[0]
