from fastapi.testclient import TestClient

from app.core.auth import AuthenticatedUser, get_current_user
from app.core.supabase import get_repository
from app.main import app


class FakeRepository:
    def __init__(self) -> None:
        self.payloads: list[tuple[str, dict]] = []

    async def get_one(self, table: str, user_id: str):
        return {"id": user_id, "role": "user", "full_name": "Existing"}

    async def get_user_one(self, table: str, user_id: str):
        return {"user_id": user_id, "allergies": []}

    async def upsert(self, table: str, payload: dict, conflict_column: str | None = None):
        self.payloads.append((table, payload))
        return payload


def setup_function() -> None:
    user = AuthenticatedUser(
        id="00000000-0000-0000-0000-000000000001",
        email="user@example.com",
        claims={},
    )
    repository = FakeRepository()
    app.dependency_overrides[get_current_user] = lambda: user
    app.dependency_overrides[get_repository] = lambda: repository


def teardown_function() -> None:
    app.dependency_overrides.clear()


def test_profile_reads_are_scoped_to_verified_user() -> None:
    response = TestClient(app).get("/api/v1/profiles/me")
    assert response.status_code == 200
    assert response.json()["id"] == "00000000-0000-0000-0000-000000000001"


def test_role_escalation_is_not_accepted() -> None:
    response = TestClient(app).put("/api/v1/profiles/me", json={"role": "admin"})
    assert response.status_code == 200
    assert "role" not in response.json()


def test_health_goal_requires_consent() -> None:
    response = TestClient(app).post(
        "/api/v1/profiles/complete-onboarding",
        json={"goal": {"dietary_goal": "lose_gradually", "consent_given": False}},
    )
    assert response.status_code == 422


def test_ordinary_user_cannot_access_admin_route() -> None:
    response = TestClient(app).get("/api/v1/auth/admin/me")
    assert response.status_code == 403
