from uuid import UUID

from fastapi.testclient import TestClient

from app.core.auth import AuthenticatedUser, get_current_user
from app.core.config import get_settings
from app.core.supabase import get_repository
from app.main import app
from app.schemas.scan import VisionEstimatedMacros, VisionFoodItem, VisionRecognitionResult
from app.services import vision as vision_service

USER_ID = "00000000-0000-0000-0000-000000000001"
FOOD_ID = "11111111-1111-1111-1111-111111111111"


class FakeScanRepository:
    def __init__(self, with_verified_food: bool = True) -> None:
        self.with_verified_food = with_verified_food
        self.saved_scans: list[dict] = []

    async def upload_storage(self, bucket: str, path: str, content: bytes, content_type: str) -> str:
        return path

    async def get_user_one(self, table: str, user_id: str):
        if table == "user_allergies":
            return {"user_id": user_id, "allergies": ["shrimp"]}
        return None

    async def get_one(self, table: str, row_id: str):
        if table == "food_items" and self.with_verified_food and row_id == FOOD_ID:
            return {"id": FOOD_ID, "name_en": "Steamed white rice", "name_bn": "সাদা ভাত", "verification_status": "verified", "is_active": True}
        return None

    async def list(self, table: str, params: dict[str, str]):
        if table == "food_items" and self.with_verified_food:
            or_filter = params.get("or", "")
            if "Steamed white rice" in or_filter or "সাদা ভাত" in or_filter:
                return [{"id": FOOD_ID, "name_en": "Steamed white rice", "name_bn": "সাদা ভাত"}]
            return []
        if table == "food_nutrients" and self.with_verified_food:
            return [
                {"value_per_100g": 130.0, "nutrients": {"nutrient_code": "ENERC_KCAL"}},
                {"value_per_100g": 2.7, "nutrients": {"nutrient_code": "PROCNT"}},
                {"value_per_100g": 28.0, "nutrients": {"nutrient_code": "CHOCDF"}},
                {"value_per_100g": 0.3, "nutrients": {"nutrient_code": "FAT"}},
                {"value_per_100g": 0.4, "nutrients": {"nutrient_code": "FIBTG"}},
                {"value_per_100g": 1.0, "nutrients": {"nutrient_code": "NA"}},
            ]
        return []

    async def upsert(self, table: str, payload: dict, conflict_column: str | None = None):
        record = {"id": "22222222-2222-2222-2222-222222222222", **payload}
        self.saved_scans.append(record)
        return record


class FakeVisionProvider(vision_service.FoodVisionProvider):
    provider_name = "fake"

    async def analyze_image(self, image_bytes: bytes, content_type: str) -> VisionRecognitionResult:
        return VisionRecognitionResult(
            food_detected=True,
            overall_confidence=0.88,
            notes="Estimated from overhead plate image",
            items=[
                VisionFoodItem(
                    name_en="Steamed white rice",
                    name_bn="সাদা ভাত",
                    serving_label="1 plate",
                    estimated_grams=200,
                    confidence=0.9,
                    ingredients_suspected=["rice"],
                    estimated_macros=VisionEstimatedMacros(calories_kcal=250, protein_g=5, carbs_g=55, fat_g=0.5, fiber_g=0.8),
                ),
                VisionFoodItem(
                    name_en="Chingri bhuna",
                    name_bn="চিংড়ি ভুনা",
                    serving_label="1 bowl",
                    estimated_grams=100,
                    confidence=0.82,
                    ingredients_suspected=["shrimp", "mustard oil"],
                    estimated_macros=VisionEstimatedMacros(calories_kcal=180, protein_g=18, carbs_g=4, fat_g=10, fiber_g=0.5),
                ),
            ],
        )


def setup_function() -> None:
    user = AuthenticatedUser(id=USER_ID, email="user@example.com", claims={"_raw_token": "tok"})
    app.dependency_overrides[get_current_user] = lambda: user


def teardown_function() -> None:
    app.dependency_overrides.clear()


def test_disabled_ai_provider_returns_503(monkeypatch) -> None:
    monkeypatch.setenv("AI_PROVIDER", "disabled")
    get_settings.cache_clear()
    app.dependency_overrides[get_repository] = lambda: FakeScanRepository()
    response = TestClient(app).post(
        "/api/v1/scans/analyze",
        files={"file": ("meal.jpg", b"fake-jpeg-bytes", "image/jpeg")},
    )
    assert response.status_code == 503
    get_settings.cache_clear()


def test_unsupported_image_type_is_rejected() -> None:
    app.dependency_overrides[get_repository] = lambda: FakeScanRepository()
    response = TestClient(app).post(
        "/api/v1/scans/analyze",
        files={"file": ("meal.gif", b"GIF89a", "image/gif")},
    )
    assert response.status_code == 415


def test_scan_analyze_enriches_verified_db_and_detects_allergens(monkeypatch) -> None:
    repo = FakeScanRepository(with_verified_food=True)
    app.dependency_overrides[get_repository] = lambda: repo
    monkeypatch.setattr("app.api.v1.scans.get_vision_provider", lambda _settings: FakeVisionProvider(model="test"))

    response = TestClient(app).post(
        "/api/v1/scans/analyze",
        files={"file": ("meal.jpg", b"fake-jpeg-bytes", "image/jpeg")},
    )
    assert response.status_code == 201
    body = response.json()
    assert body["status"] == "completed"
    assert len(body["items"]) == 2
    assert body["items"][0]["nutrition_source"] == "verified_database"
    assert body["items"][0]["nutrition"]["calories_kcal"] == 260.0
    assert body["items"][0]["nutrition"]["sodium_mg"] == 2.0
    assert body["items"][0]["nutrition"]["sugar_g"] is None
    assert body["items"][1]["nutrition_source"] == "missing_verified_data"
    assert body["items"][1]["nutrition"]["calories_kcal"] is None
    assert body["allergy_warnings"][0]["allergen"] == "shrimp"
    assert UUID(body["scan_id"])
