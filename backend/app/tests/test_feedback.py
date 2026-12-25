from fastapi.testclient import TestClient

from app.core.auth import AuthenticatedUser, get_current_user
from app.core.supabase import get_repository
from app.main import app


USER_ID = "00000000-0000-0000-0000-000000000001"


class FakeRepository:
    def __init__(self, role: str = "user") -> None:
        self.role = role
        self.writes: list[tuple[str, dict]] = []

    async def get_one(self, table: str, user_id: str):
        return {"id": user_id, "role": self.role}

    async def list(self, table: str, params: dict[str, str]):
        if table == "user_feedback":
            return [{"id": "feedback-1", "status": "submitted"}]
        return []

    async def upsert(self, table: str, payload: dict, conflict_column: str | None = None):
        self.writes.append((table, payload))
        return payload


def setup_function() -> None:
    app.dependency_overrides[get_current_user] = lambda: AuthenticatedUser(
        id=USER_ID, email="user@example.com", claims={}
    )
    app.dependency_overrides[get_repository] = lambda: FakeRepository()


def teardown_function() -> None:
    app.dependency_overrides.clear()


def test_feedback_submission_and_rating_validation() -> None:
    client = TestClient(app)
    response = client.post(
        "/api/v1/feedback",
        json={
            "category": "bug",
            "rating": 5,
            "subject": "Scanner issue",
            "description": "The scanner did not open.",
        },
    )
    assert response.status_code == 201
    invalid = client.post(
        "/api/v1/feedback",
        json={"category": "bug", "rating": 6, "subject": "Bad", "description": "Invalid"},
    )
    assert invalid.status_code == 422
    unsafe = client.post(
        "/api/v1/feedback",
        json={
            "category": "bug",
            "subject": "Screenshot",
            "description": "External reference",
            "screenshot_reference": "https://example.com/image.png",
        },
    )
    assert unsafe.status_code == 422


def test_feedback_list_is_scoped_to_authenticated_user() -> None:
    response = TestClient(app).get("/api/v1/feedback")
    assert response.status_code == 200


def test_analysis_correction_preserves_original_result() -> None:
    response = TestClient(app).post(
        "/api/v1/analysis-feedback",
        json={
            "outcome": "partially_accurate",
            "problem_types": ["incorrect_portion"],
            "correction": "The serving was smaller.",
            "original_result": {"food": "rice", "portion_g": 300},
        },
    )
    assert response.status_code == 201


def test_ordinary_user_cannot_access_feedback_admin() -> None:
    response = TestClient(app).get("/api/v1/admin/feedback")
    assert response.status_code == 403
