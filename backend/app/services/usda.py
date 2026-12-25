from typing import Any

import httpx

from app.core.config import Settings


class USDAFoodDataService:
    """Backend-only USDA FoodData Central client preserving source identifiers."""

    def __init__(self, settings: Settings) -> None:
        self._settings = settings

    async def search(self, query: str, page_size: int = 20) -> dict[str, Any]:
        if not self._settings.usda_api_key:
            raise RuntimeError("USDA_API_KEY is not configured")
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.get(
                f"{self._settings.usda_base_url}/foods/search",
                params={"api_key": self._settings.usda_api_key, "query": query, "pageSize": page_size},
            )
        response.raise_for_status()
        return response.json()

    async def get_food(self, fdc_id: str) -> dict[str, Any]:
        if not self._settings.usda_api_key:
            raise RuntimeError("USDA_API_KEY is not configured")
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.get(
                f"{self._settings.usda_base_url}/food/{fdc_id}",
                params={"api_key": self._settings.usda_api_key},
            )
        response.raise_for_status()
        return response.json()
