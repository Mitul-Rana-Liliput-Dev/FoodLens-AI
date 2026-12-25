import base64
import json
import re
from abc import ABC, abstractmethod
from typing import Any

import httpx
from fastapi import HTTPException, status

from app.core.config import Settings
from app.schemas.scan import VisionRecognitionResult

FOOD_VISION_PROMPT = """
You are a Bangladesh-first nutrition vision assistant.
Inspect the meal image and identify every visible food and beverage item, prioritizing Bangladeshi dishes and common household servings (e.g., 1 cup steamed rice, 1 bowl dal, 1 piece rui fish curry, bharta, khichuri, biryani, roti, paratha, cha) as well as international foods.

Return ONLY valid JSON matching this exact schema:
{
  "food_detected": true,
  "overall_confidence": 0.85,
  "notes": "Brief note about visibility, mixed dish assumptions, or cooking oil uncertainty",
  "items": [
    {
      "name_en": "Steamed white rice",
      "name_bn": "সাদা ভাত",
      "serving_label": "1 medium plate",
      "estimated_grams": 200,
      "confidence": 0.9,
      "uncertainty_note": "Portion depth estimated visually",
      "ingredients_suspected": ["rice"],
      "estimated_macros": {
        "calories_kcal": 260,
        "protein_g": 5.4,
        "carbs_g": 56.0,
        "fat_g": 0.6,
        "fiber_g": 0.8
      }
    }
  ]
}

Rules:
- If no food or drink is visible, set "food_detected": false, "overall_confidence": 0.0, and "items": [].
- Never pretend certainty: lower confidence and explain in "uncertainty_note" if oil, hidden ingredients, or portion size is unclear.
- "estimated_grams" must be > 0 when food_detected is true.
- Include "ingredients_suspected" for allergen awareness (e.g., milk, egg, fish, shrimp/prawn, peanut, wheat/gluten, soy, mustard).
""".strip()


def _extract_json(raw_text: str) -> dict[str, Any]:
    cleaned = raw_text.strip()
    fenced = re.search(r"```(?:json)?\s*(\{.*\})\s*```", cleaned, flags=re.DOTALL)
    if fenced:
        cleaned = fenced.group(1)
    return json.loads(cleaned)


class FoodVisionProvider(ABC):
    provider_name: str

    def __init__(self, model: str | None = None) -> None:
        self.model = model

    @abstractmethod
    async def analyze_image(self, image_bytes: bytes, content_type: str) -> VisionRecognitionResult:
        """Analyze a meal image and return structured food recognition estimates."""


class GeminiVisionProvider(FoodVisionProvider):
    provider_name = "gemini"

    def __init__(self, api_key: str, model: str = "gemini-2.5-flash") -> None:
        super().__init__(model=model)
        self._api_key = api_key

    async def analyze_image(self, image_bytes: bytes, content_type: str) -> VisionRecognitionResult:
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{self.model}:generateContent"
        payload = {
            "contents": [
                {
                    "parts": [
                        {"text": FOOD_VISION_PROMPT},
                        {
                            "inline_data": {
                                "mime_type": content_type,
                                "data": base64.b64encode(image_bytes).decode("ascii"),
                            }
                        },
                    ]
                }
            ],
            "generationConfig": {
                "temperature": 0.2,
                "responseMimeType": "application/json",
            },
        }
        async with httpx.AsyncClient(timeout=45) as client:
            response = await client.post(url, params={"key": self._api_key}, json=payload)
        if response.status_code >= 400:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="AI vision provider request failed",
            )
        body = response.json()
        try:
            text = body["candidates"][0]["content"]["parts"][0]["text"]
            return VisionRecognitionResult.model_validate(_extract_json(text))
        except (KeyError, IndexError, TypeError, ValueError) as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="AI vision provider returned an invalid recognition payload",
            ) from exc


class OpenAIVisionProvider(FoodVisionProvider):
    provider_name = "openai"

    def __init__(self, api_key: str, model: str = "gpt-4o-mini") -> None:
        super().__init__(model=model)
        self._api_key = api_key

    async def analyze_image(self, image_bytes: bytes, content_type: str) -> VisionRecognitionResult:
        encoded = base64.b64encode(image_bytes).decode("ascii")
        payload = {
            "model": self.model,
            "temperature": 0.2,
            "response_format": {"type": "json_object"},
            "messages": [
                {
                    "role": "user",
                    "content": [
                        {"type": "text", "text": FOOD_VISION_PROMPT},
                        {
                            "type": "image_url",
                            "image_url": {"url": f"data:{content_type};base64,{encoded}"},
                        },
                    ],
                }
            ],
        }
        async with httpx.AsyncClient(timeout=45) as client:
            response = await client.post(
                "https://api.openai.com/v1/chat/completions",
                headers={"Authorization": f"Bearer {self._api_key}"},
                json=payload,
            )
        if response.status_code >= 400:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="AI vision provider request failed",
            )
        body = response.json()
        try:
            text = body["choices"][0]["message"]["content"]
            return VisionRecognitionResult.model_validate(_extract_json(text))
        except (KeyError, IndexError, TypeError, ValueError) as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="AI vision provider returned an invalid recognition payload",
            ) from exc


def get_vision_provider(settings: Settings) -> FoodVisionProvider:
    provider = settings.ai_provider.strip().lower()
    if provider in {"", "disabled"}:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="AI food recognition is currently disabled. Configure AI_PROVIDER and AI_API_KEY.",
        )
    if not settings.ai_api_key:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="AI_API_KEY is not configured for the selected AI provider.",
        )
    if provider == "gemini":
        return GeminiVisionProvider(api_key=settings.ai_api_key, model=settings.ai_model or "gemini-2.5-flash")
    if provider == "openai":
        return OpenAIVisionProvider(api_key=settings.ai_api_key, model=settings.ai_model or "gpt-4o-mini")
    raise HTTPException(
        status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
        detail=f"Unsupported AI provider: {settings.ai_provider}",
    )
