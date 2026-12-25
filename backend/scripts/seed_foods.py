"""Seed starter Bangladeshi food catalog into Supabase using service-role credentials.

Usage (from backend/):
    python -m scripts.seed_foods --file data/bangladeshi_foods_starter.json
"""

import argparse
import asyncio
import json
from pathlib import Path
from typing import Any

import httpx

from app.core.config import get_settings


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


async def seed_file(file_path: Path) -> None:
    settings = get_settings()
    if not settings.supabase_url or not settings.supabase_service_role_key:
        raise RuntimeError("SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY must be set in .env")

    rows = json.loads(file_path.read_text(encoding="utf-8"))
    if not isinstance(rows, list):
        raise ValueError("Seed file root must be a JSON array")

    rest_url = f"{settings.supabase_url.rstrip('/')}/rest/v1"
    headers = {
        "apikey": settings.supabase_service_role_key,
        "Authorization": f"Bearer {settings.supabase_service_role_key}",
        "Content-Type": "application/json",
    }

    async with httpx.AsyncClient(timeout=20) as client:
        cat_resp = await client.get(f"{rest_url}/food_categories", headers=headers, params={"select": "id,name_en"})
        cat_resp.raise_for_status()
        categories = {c["name_en"].strip().lower(): c["id"] for c in cat_resp.json()}

        seeded = 0
        for row in rows:
            category_id = row.get("category_id") or categories.get(str(row.get("category_name", "")).strip().lower())
            if not category_id:
                print(f"Skipping '{row.get('name_en')}': unknown category '{row.get('category_name')}'")
                continue

            food = await _upsert(
                client,
                rest_url,
                headers,
                "food_items",
                {
                    "category_id": category_id,
                    "name_en": row["name_en"],
                    "name_bn": row["name_bn"],
                    "food_type": row["food_type"],
                    "food_state": row["food_state"],
                    "cooking_method": row.get("cooking_method"),
                    "verification_status": row.get("verification_status", "pending_review"),
                },
                on_conflict="name_en,food_state,cooking_method",
            )
            food_id = food.get("id")
            if not food_id:
                continue

            for alias in row.get("aliases") or []:
                text = str(alias["alias"]).strip()
                await _upsert(
                    client,
                    rest_url,
                    headers,
                    "food_aliases",
                    {
                        "food_id": food_id,
                        "alias": text,
                        "language": alias.get("language", "en"),
                        "normalized_alias": text.lower(),
                    },
                    on_conflict="food_id,normalized_alias",
                )

            for serving in row.get("servings") or []:
                await _upsert(
                    client,
                    rest_url,
                    headers,
                    "food_serving_sizes",
                    {
                        "food_id": food_id,
                        "label_en": serving["label_en"],
                        "label_bn": serving.get("label_bn") or serving["label_en"],
                        "unit": serving["unit"],
                        "quantity": serving.get("quantity", 1),
                        "grams_equivalent": serving.get("grams_equivalent"),
                        "is_verified_weight": bool(serving.get("is_verified_weight", False)),
                    },
                    on_conflict="food_id,label_en,quantity,unit",
                )
            seeded += 1
        print(f"Successfully seeded {seeded} food item(s).")


def main() -> None:
    parser = argparse.ArgumentParser(description="Seed FoodLens starter food records into Supabase.")
    parser.add_argument("--file", default="data/bangladeshi_foods_starter.json", help="Path to JSON dataset")
    args = parser.parse_args()
    asyncio.run(seed_file(Path(args.file)))


if __name__ == "__main__":
    main()
