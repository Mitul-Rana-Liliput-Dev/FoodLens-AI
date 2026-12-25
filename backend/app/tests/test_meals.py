from fastapi.testclient import TestClient

from app.core.auth import AuthenticatedUser, get_current_user
from app.core.supabase import get_repository
from app.main import app

USER_ID = "00000000-0000-0000-0000-000000000001"
MEAL_ID = "33333333-3333-3333-3333-333333333333"


class FakeMealsRepository:
    def __init__(self) -> None:
        self.meals: list[dict] = []

    async def get_one(self, table: str, row_id: str):
        if table == "profiles":
            return {
                "id": row_id,
                "gender": "male",
                "height_cm": 172,
                "current_weight_kg": 70,
                "date_of_birth": "1996-05-10",
            }
        return None

    async def get_user_one(self, table: str, user_id: str):
        if table == "user_goals":
            return {"user_id": user_id, "activity_level": "moderately_active", "dietary_goal": "maintain"}
        return None

    async def list(self, table: str, params: dict[str, str]):
        if table == "meal_logs":
            return [
                {
                    "id": MEAL_ID,
                    "meal_type": "lunch",
                    "meal_date": "2026-12-14",
                    "meal_log_items": [
                        {
                            "food_name_en": "Steamed white rice",
                            "grams": 200,
                            "calories_kcal": 260,
                            "protein_g": 5.4,
                            "carbs_g": 56.0,
                            "fat_g": 0.6,
                            "fiber_g": 0.8,
                        }
                    ],
                }
            ]
        return []

    async def upsert(self, table: str, payload, conflict_column: str | None = None):
        if isinstance(payload, list):
            return [{"id": f"item-{idx}", **row} for idx, row in enumerate(payload)]
        saved = {"id": MEAL_ID, **payload}
        self.meals.append(saved)
        return saved

    async def delete(self, table: str, row_id: str) -> None:
        return None

    async def delete_where(self, table: str, params: dict[str, str]) -> None:
        return None


def setup_function() -> None:
    user = AuthenticatedUser(id=USER_ID, email="user@example.com", claims={"_raw_token": "tok"})
    app.dependency_overrides[get_current_user] = lambda: user
    app.dependency_overrides[get_repository] = lambda: FakeMealsRepository()


def teardown_function() -> None:
    app.dependency_overrides.clear()


def test_personalized_daily_targets_are_computed() -> None:
    response = TestClient(app).get("/api/v1/meals/targets")
    assert response.status_code == 200
    data = response.json()
    assert data["is_personalized"] is True
    assert data["source"] == "calculated_mifflin_st_jeor"
    assert 2000 <= data["daily_calorie_target"] <= 3000


def test_log_meal_creates_meal_and_items() -> None:
    response = TestClient(app).post(
        "/api/v1/meals",
        json={
            "meal_type": "lunch",
            "meal_date": "2026-12-14",
            "items": [
                {
                    "food_name_en": "Steamed white rice",
                    "food_name_bn": "সাদা ভাত",
                    "grams": 200,
                    "calories_kcal": 260,
                    "protein_g": 5.4,
                    "carbs_g": 56,
                    "fat_g": 0.6,
                    "fiber_g": 0.8,
                    "nutrition_source": "verified_database",
                }
            ],
        },
    )
    assert response.status_code == 201
    body = response.json()
    assert body["totals"]["calories_kcal"] == 260.0
    assert len(body["items"]) == 1


def test_list_meals_returns_totals_and_remaining() -> None:
    response = TestClient(app).get("/api/v1/meals?date=2026-12-14")
    assert response.status_code == 200
    body = response.json()
    assert body["totals"]["calories_kcal"] == 260.0
    assert body["remaining"]["calories_kcal"] == body["targets"]["daily_calorie_target"] - 260.0


def test_update_meal_updates_metadata_and_items() -> None:
    response = TestClient(app).patch(
        f"/api/v1/meals/{MEAL_ID}",
        json={
            "meal_type": "dinner",
            "notes": "Updated portion",
            "items": [
                {
                    "food_name_en": "Steamed white rice",
                    "grams": 150,
                    "calories_kcal": 195,
                    "protein_g": 4.05,
                    "carbs_g": 42,
                    "fat_g": 0.45,
                    "fiber_g": 0.6,
                    "nutrition_source": "verified_database",
                }
            ],
        },
    )
    assert response.status_code == 200
    body = response.json()
    assert body["meal_type"] == "dinner"
    assert body["totals"]["calories_kcal"] == 195.0
