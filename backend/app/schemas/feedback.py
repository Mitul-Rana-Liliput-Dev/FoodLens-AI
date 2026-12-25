from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field, field_validator


class FeedbackCreate(BaseModel):
    category: Literal["general", "bug", "feature_request", "ui_ux", "food_recognition", "nutrition", "portion_estimate", "performance"]
    rating: int | None = Field(default=None, ge=1, le=5)
    subject: str = Field(min_length=1, max_length=160)
    description: str = Field(min_length=1, max_length=5000)
    priority: Literal["low", "normal", "high", "urgent"] = "normal"
    related_scan_id: UUID | None = None
    screenshot_reference: str | None = Field(default=None, max_length=500)

    @field_validator("screenshot_reference")
    @classmethod
    def restrict_screenshot_reference(cls, value: str | None) -> str | None:
        if value is not None and (value.startswith("http://") or value.startswith("https://") or value.startswith("/")):
            raise ValueError("Use the authenticated screenshot upload endpoint")
        return value


class FeedbackUpdate(BaseModel):
    description: str = Field(min_length=1, max_length=5000)


class AnalysisFeedbackCreate(BaseModel):
    scan_id: UUID | None = None
    outcome: Literal["accurate", "partially_accurate", "incorrect"]
    problem_types: list[Literal["wrong_food_detected", "missing_food_item", "wrong_food_name", "incorrect_portion", "incorrect_ingredients", "incorrect_nutrition"]] = Field(default_factory=list, max_length=10)
    correction: str | None = Field(default=None, max_length=3000)
    original_result: dict


class AdminFeedbackUpdate(BaseModel):
    status: Literal["submitted", "under_review", "in_progress", "resolved", "declined"]
    admin_response: str | None = Field(default=None, max_length=5000)
    priority: Literal["low", "normal", "high", "urgent"] | None = None


class FeedbackResponse(FeedbackCreate):
    id: UUID
    user_id: UUID
    status: str
    admin_response: str | None
    created_at: datetime
    updated_at: datetime
    resolved_at: datetime | None
