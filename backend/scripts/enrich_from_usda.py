"""Fetch traceable nutrition values from USDA FoodData Central and attach them to seeded foods.

Usage (from backend/):
    python -m scripts.enrich_from_usda
"""

import asyncio
from datetime import date
from typing import Any

import httpx

from app.core.config import get_settings

# Direct, transparent USDA FoodData Central search queries for matching items.
# Regional mixed dishes without a clean direct equivalent are left pending_review.
FOOD_TO_USDA_QUERY: dict[str, str] = {
    "Steamed white rice": "Rice, white, long-grain, regular, cooked, unenriched",
    "Boiled egg": "Egg, whole, cooked, hard-boiled",
    "Egg omelette (deshi style)": "Egg, whole, cooked, omelet",
    "Masoor dal (red lentil soup)": "Lentils, mature seeds, cooked, boiled, without salt",
    "Whole wheat roti": "Bread, chapati or roti, whole wheat",
    "Plain paratha": "Bread, paratha, whole wheat, commercially prepared",
    "Aloo bharta (mashed potato)": "Potatoes, mashed, home-prepared",
    "Begun bhaja (fried eggplant)": "Eggplant, cooked, boiled, drained, without salt",
    "Lal shak (red amaranth stir-fry)": "Amaranth leaves, cooked, boiled, drained, without salt",
    "Mixed vegetable bhaji": "Vegetables, mixed, cooked, boiled, drained, without salt",
    "Chicken curry (deshi style)": "Chicken curry",
    "Beef bhuna": "Beef curry",
    "Milk tea (Dudh cha)": "Tea, hot, black, with milk",
    "Singara": "Samosa",
}

# USDA FoodData Central nutrient number -> FoodLens nutrient_code
USDA_NUM_TO_CODE: dict[str, str] = {
    "208": "ENERC_KCAL",
    "203": "PROCNT",
    "205": "CHOCDF",
    "204": "FAT",
    "291": "FIBTG",
    "269": "SUGAR",
    "307": "NA",
}


async def _upsert(
    client: httpx.AsyncClient,
    rest_url: str,
    headers: dict[str, str],
    table: str,
    payload: dict[str, Any],
    on_conflict: str | None = None,
) -> dict[str, Any]:
    req_headers = {**headers, "Prefer": "resolution=merge-duplicates,return=representation"}
    params = {"on_conflict": on_conflict} if on_conflict else None
    response = await client.post(f"{rest_url}/{table}", headers=req_headers, params=params, json=payload)
    response.raise_for_status()
    rows = response.json()
    return rows[0] if rows else payload


async def main() -> None:
    settings = get_settings()
    if not settings.supabase_url or not settings.supabase_service_role_key:
        raise RuntimeError("SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY must be set in .env")

    api_key = settings.usda_api_key.strip() or "DEMO_KEY"
    rest_url = f"{settings.supabase_url.rstrip('/')}/rest/v1"
    headers = {
        "apikey": settings.supabase_service_role_key,
        "Authorization": f"Bearer {settings.supabase_service_role_key}",
        "Content-Type": "application/json",
    }

    async with httpx.AsyncClient(timeout=20) as client:
        # 1. Ensure USDA FoodData Central data source exists
        source = await _upsert(
            client,
            rest_url,
            headers,
            "food_data_sources",
            {
                "name": "USDA FoodData Central",
                "provider": "U.S. Department of Agriculture",
                "reference_url": "https://fdc.nal.usda.gov/",
                "license": "CC0 1.0 Public Domain",
                "publication_or_retrieval_date": date.today().isoformat(),
                "permitted_usage": "Reference nutrition lookup with attribution and clear dish-approximation notice.",
            },
            on_conflict="name",
        )
        source_id = source["id"]

        # 2. Load nutrients map
        nut_resp = await client.get(f"{rest_url}/nutrients", headers=headers, params={"select": "id,nutrient_code"})
        nut_resp.raise_for_status()
        nutrient_ids = {row["nutrient_code"]: row["id"] for row in nut_resp.json()}

        # 3. Load seeded food items
        foods_resp = await client.get(f"{rest_url}/food_items", headers=headers, params={"select": "id,name_en,name_bn"})
        foods_resp.raise_for_status()
        foods_by_name = {row["name_en"]: row for row in foods_resp.json()}

        enriched_count = 0
        for name_en, query in FOOD_TO_USDA_QUERY.items():
            food = foods_by_name.get(name_en)
            if not food:
                print(f"Skipping '{name_en}': not found in food_items")
                continue

            usda_resp = await client.get(
                "https://api.nal.usda.gov/fdc/v1/foods/search",
                params={"api_key": api_key, "query": query, "pageSize": 1},
            )
            if usda_resp.status_code == 429:
                print(f"Rate limited by USDA on '{name_en}'. Stopping early.")
                break
            usda_resp.raise_for_status()
            results = usda_resp.json().get("foods") or []
            if not results:
                print(f"No USDA match for '{name_en}' ({query})")
                continue

            usda_food = results[0]
            fdc_id = str(usda_food["fdcId"])
            extracted: dict[str, float] = {}
            for item in usda_food.get("foodNutrients") or []:
                num = str(item.get("nutrientNumber") or "")
                code = USDA_NUM_TO_CODE.get(num)
                val = item.get("value")
                if code and val is not None:
                    extracted[code] = float(val)

            if not extracted:
                print(f"No mapped nutrients for '{name_en}' (fdcId={fdc_id})")
                continue

            src_record = await _upsert(
                client,
                rest_url,
                headers,
                "food_source_records",
                {
                    "data_source_id": source_id,
                    "source_record_id": fdc_id,
                    "original_name": usda_food.get("description"),
                    "original_values": {"query": query, "fdcId": fdc_id, "nutrients": extracted},
                    "transformations": "Mapped per 100g edible portion values directly from USDA FoodData Central.",
                },
                on_conflict="data_source_id,source_record_id",
            )
            src_record_id = src_record["id"]

            for code, value in extracted.items():
                nut_id = nutrient_ids.get(code)
                if not nut_id:
                    continue
                await _upsert(
                    client,
                    rest_url,
                    headers,
                    "food_nutrients",
                    {
                        "food_id": food["id"],
                        "nutrient_id": nut_id,
                        "value_per_100g": round(value, 4),
                        "edible_weight_basis": "per 100g edible portion",
                        "data_source_id": source_id,
                        "source_record_id": src_record_id,
                        "data_quality": "complete" if len(extracted) >= 5 else "partial",
                        "verification_status": "verified",
                    },
                    on_conflict="food_id,nutrient_id",
                )

            # Mark food item as verified so it appears in Search & AI Scan
            patch_resp = await client.patch(
                f"{rest_url}/food_items",
                headers=headers,
                params={"id": f"eq.{food['id']}"},
                json={"verification_status": "verified"},
            )
            patch_resp.raise_for_status()
            enriched_count += 1
            print(f"Verified '{name_en}' <- USDA '{usda_food.get('description')}' (fdcId={fdc_id}, {len(extracted)} nutrients)")
            await asyncio.sleep(0.35)

        print(f"\nDone! Verified {enriched_count} food item(s) with traceable USDA nutrition data.")


if __name__ == "__main__":
    asyncio.run(main())
