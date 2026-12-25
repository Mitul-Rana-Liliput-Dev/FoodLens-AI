# API design

The FastAPI application exposes OpenAPI at `/docs` and `/openapi.json`.
Version 1 routes live under `/api/v1`.

## Foundation endpoint

`GET /api/v1/health` returns service identity and application environment. It
does not claim that PostgreSQL, Supabase, or an AI provider is available.

Authenticated endpoints require `Authorization: Bearer <Supabase access token>`.
The backend verifies the token signature, audience, expiry, and subject.

## Authentication and profiles

- `GET /api/v1/auth/me`
- `GET /api/v1/profiles/me`
- `PUT /api/v1/profiles/me`
- `POST /api/v1/profiles/complete-onboarding`
- `GET|PUT /api/v1/profiles/preferences`
- `GET|PUT /api/v1/profiles/allergies`

Health-related onboarding fields require explicit consent. Role changes are not
accepted by profile schemas and are blocked by a database trigger.

## Food data

- `GET /api/v1/foods`
- `GET /api/v1/foods/search?q=...`
- `GET /api/v1/foods/categories`
- `GET /api/v1/foods/{id}`
- `GET /api/v1/foods/{id}/details`
- `GET /api/v1/foods/{id}/nutrients`
- `GET /api/v1/foods/{id}/servings`
- `GET|POST|PUT|DELETE /api/v1/admin/foods`
- `POST /api/v1/admin/foods/{id}/verify`
- `POST /api/v1/admin/foods/{id}/reject`
- `POST /api/v1/admin/foods/import`
- `POST /api/v1/admin/foods/import/commit`
- `GET /api/v1/admin/foods/usda/search`
- `POST /api/v1/admin/foods/usda/import/{fdc_id}`

## AI food scans and meal logging

- `POST /api/v1/scans/analyze`
- `GET /api/v1/scans`
- `GET /api/v1/scans/{scan_id}`
- `GET|PUT /api/v1/meals/targets`
- `POST /api/v1/meals`
- `GET /api/v1/meals?date=YYYY-MM-DD`
- `GET /api/v1/meals/summary?days=7`
- `DELETE /api/v1/meals/{meal_id}`
- `DELETE /api/v1/auth/me`

Public food routes use Supabase RLS and expose verified records only. Admin
routes require a verified access token and an administrator role.

## Feedback

Feedback routes require a verified user token. User reads and updates are
ownership-scoped. Admin routes require an administrator role. Screenshot uploads
accept only PNG, JPEG, and WebP files up to 5 MB and return a private storage
reference, not a public URL.
