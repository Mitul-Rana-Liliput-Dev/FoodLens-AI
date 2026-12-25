from __future__ import annotations

from typing import Any

import httpx
from fastapi import Depends, HTTPException, status

from app.core.auth import AuthenticatedUser, get_current_user
from app.core.config import Settings, get_settings


class SupabaseRepository:
    def __init__(self, settings: Settings, user: AuthenticatedUser | None = None) -> None:
        if not settings.supabase_url:
            raise HTTPException(status_code=503, detail="Supabase is not configured")
        self._base_url = f"{settings.supabase_url.rstrip('/')}/rest/v1"
        self._headers = {
            "apikey": settings.supabase_anon_key,
            "Authorization": f"Bearer {user.claims.get('_raw_token', '')}" if user else f"Bearer {settings.supabase_anon_key}",
            "Content-Type": "application/json",
        }

    async def get_one(self, table: str, user_id: str) -> dict[str, Any] | None:
        return await self._get_one_with_params(table, {"id": f"eq.{user_id}"})

    async def get_user_one(self, table: str, user_id: str) -> dict[str, Any] | None:
        return await self._get_one_with_params(table, {"user_id": f"eq.{user_id}"})

    async def list(self, table: str, params: dict[str, str]) -> list[dict[str, Any]]:
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.get(f"{self._base_url}/{table}", headers=self._headers, params=params)
        if response.status_code >= 400:
            raise HTTPException(status_code=502, detail="Supabase request failed")
        return response.json()

    async def _get_one_with_params(self, table: str, filters: dict[str, str]) -> dict[str, Any] | None:
        params = {**filters, "select": "*", "limit": "1"}
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.get(f"{self._base_url}/{table}", headers=self._headers, params=params)
        if response.status_code >= 400:
            raise HTTPException(status_code=502, detail="Supabase request failed")
        records = response.json()
        return records[0] if records else None

    async def upsert(self, table: str, payload: dict[str, Any] | list[dict[str, Any]], conflict_column: str | None = None) -> Any:
        headers = {**self._headers, "Prefer": "resolution=merge-duplicates,return=representation"}
        params = {"on_conflict": conflict_column} if conflict_column else None
        async with httpx.AsyncClient(timeout=15) as client:
            response = await client.post(f"{self._base_url}/{table}", headers=headers, params=params, json=payload)
        if response.status_code >= 400:
            raise HTTPException(status_code=502, detail="Supabase request failed")
        records = response.json()
        if isinstance(payload, list):
            return records
        return records[0] if records else payload

    async def delete_auth_user(self, settings: Settings, user_id: str) -> None:
        if not settings.supabase_service_role_key:
            raise HTTPException(status_code=503, detail="Account deletion requires service role configuration")
        auth_admin_url = f"{settings.supabase_url.rstrip('/')}/auth/v1/admin/users/{user_id}"
        headers = {
            "apikey": settings.supabase_service_role_key,
            "Authorization": f"Bearer {settings.supabase_service_role_key}",
        }
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.delete(auth_admin_url, headers=headers)
        if response.status_code >= 400:
            raise HTTPException(status_code=502, detail="Unable to delete user account")

    async def replace_user_rows(self, table: str, user_id: str, payload: dict[str, Any]) -> dict[str, Any]:
        headers = {**self._headers, "Prefer": "resolution=merge-duplicates,return=representation"}
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.post(f"{self._base_url}/{table}", headers=headers, json=payload)
        if response.status_code >= 400:
            raise HTTPException(status_code=502, detail="Supabase request failed")
        records = response.json()
        return records[0] if records else payload

    async def delete(self, table: str, row_id: str) -> None:
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.delete(
                f"{self._base_url}/{table}",
                headers=self._headers,
                params={"id": f"eq.{row_id}"},
            )
        if response.status_code >= 400:
            raise HTTPException(status_code=502, detail="Supabase request failed")

    async def delete_where(self, table: str, params: dict[str, str]) -> None:
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.delete(
                f"{self._base_url}/{table}",
                headers=self._headers,
                params=params,
            )
        if response.status_code >= 400:
            raise HTTPException(status_code=502, detail="Supabase request failed")

    async def upload_storage(self, bucket: str, path: str, content: bytes, content_type: str) -> str:
        async with httpx.AsyncClient(timeout=20) as client:
            response = await client.post(
                f"{self._base_url.rsplit('/rest/v1', 1)[0]}/storage/v1/object/{bucket}/{path}",
                headers={**self._headers, "Content-Type": content_type, "x-upsert": "false"},
                content=content,
            )
        if response.status_code >= 400:
            raise HTTPException(status_code=502, detail="Screenshot upload failed")
        return path


async def get_repository(
    user: AuthenticatedUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> SupabaseRepository:
    return SupabaseRepository(settings, user)


async def get_public_repository(settings: Settings = Depends(get_settings)) -> SupabaseRepository:
    return SupabaseRepository(settings)
