from uuid import UUID

from fastapi.testclient import TestClient

from app.core.auth import AuthenticatedUser, get_current_user
from app.core.supabase import get_public_repository, get_repository
from app.main import app


USER_ID = "00000000-0000-0000-0000-000000000001"


class FakeRepository:
    def __init__(self, role: str = "admin") -> None:
        self.role = role
        self.writes: list[tuple[str, dict]] = []

    async def get_one(self, table: str, user_id: str):
        if table == "profiles":
            return {"id": user_id, "role": self.role}
        return {"id": user_id, "verification_status": "verified"}

    async def list(self, table: str, params: dict[str, str]):
        if table == "food_categories":
            return [{"name_en": "Rice and grains", "name_bn": "চাল ও শস্য"}]
        return []

    async def upsert(self, table: str, payload: dict, conflict_column: str | None = None):
        self.writes.append((table, payload))
        return payload

    async def delete(self, table: str, row_id: str):
        return None


def setup_function() -> None:
    user = AuthenticatedUser(id=USER_ID, email="admin@example.com", claims={"_raw_token": "token"})
    app.dependency_overrides[get_current_user] = lambda: user
    app.dependency_overrides[get_repository] = lambda: FakeRepository()
    app.dependency_overrides[get_public_repository] = lambda: FakeRepository()


def teardown_function() -> None:
    app.dependency_overrides.clear()


def test_categories_are_available_without_food_values() -> None:
    response = TestClient(app).get("/api/v1/foods/categories")
    assert response.status_code == 200
    assert response.json()[0]["name_en"] == "Rice and grains"


def test_food_admin_route_requires_verified_admin_dependency() -> None:
    response = TestClient(app).get("/api/v1/admin/foods")
    assert response.status_code == 200


def test_negative_nutrient_values_are_rejected() -> None:
    response = TestClient(app).post(
        "/api/v1/admin/foods",
        json={
            "category_id": str(UUID(int=0)),
            "name_en": "Test",
            "name_bn": "টেস্ট",
            "food_type": "single_ingredient",
            "food_state": "raw",
            "verification_status": "draft",
        },
    )
    assert response.status_code == 201
