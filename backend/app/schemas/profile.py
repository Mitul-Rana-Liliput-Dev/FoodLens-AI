from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field, model_validator


class ProfileUpdate(BaseModel):
    full_name: str | None = Field(default=None, max_length=120)
    date_of_birth: date | None = None
    gender: Literal["male", "female", "other"] | None = None
    height_cm: float | None = Field(default=None, gt=0, le=300)
    current_weight_kg: float | None = Field(default=None, gt=0, le=500)
    goal_weight_kg: float | None = Field(default=None, gt=0, le=500)
    country: str | None = Field(default=None, max_length=100)
    preferred_language: Literal["en", "bn"] = "en"


class ProfileResponse(ProfileUpdate):
    id: UUID
    role: Literal["user", "admin", "super_admin"]
    created_at: datetime
    updated_at: datetime


class GoalUpdate(BaseModel):
    activity_level: Literal["sedentary", "lightly_active", "moderately_active", "very_active", "extra_active"] | None = None
    dietary_goal: Literal["maintain", "lose_gradually", "gain_gradually", "healthy_eating"] | None = None
    consent_given: bool = False

    @model_validator(mode="after")
    def require_consent_for_health_data(self) -> "GoalUpdate":
        if (self.activity_level is not None or self.dietary_goal is not None) and not self.consent_given:
            raise ValueError("Informed consent is required for health-related goals")
        return self


class PreferencesUpdate(BaseModel):
    dietary_preference: Literal["vegetarian", "non_vegetarian", "vegan", "other"] | None = None
    food_preferences: list[str] = Field(default_factory=list, max_length=50)


class AllergiesUpdate(BaseModel):
    allergies: list[str] = Field(default_factory=list, max_length=50)


class OnboardingRequest(ProfileUpdate):
    goal: GoalUpdate
    preferences: PreferencesUpdate = Field(default_factory=PreferencesUpdate)
    allergies: AllergiesUpdate = Field(default_factory=AllergiesUpdate)

    @model_validator(mode="after")
    def restrict_minor_weight_targets(self) -> "OnboardingRequest":
        if self.date_of_birth is None:
            return self
        today = date.today()
        age = today.year - self.date_of_birth.year - (
            (today.month, today.day) < (self.date_of_birth.month, self.date_of_birth.day)
        )
        if age < 18 and self.goal.dietary_goal in {"lose_gradually", "gain_gradually"}:
            raise ValueError("Weight-management targets are available only to adults")
        return self


class ConsentCreate(BaseModel):
    consent_type: Literal["health_data", "terms", "privacy"]
    granted: bool
