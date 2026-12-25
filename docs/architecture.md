# Architecture

FoodLens AI is split into three clients/services:

1. Flutter owns the mobile experience, local state, camera/gallery flows, and
   public client configuration.
2. FastAPI owns authenticated business logic, nutrition calculations, AI
   provider calls, validation, audit events, and privileged integrations.
3. Next.js owns the separate operations dashboard and calls protected API
   routes; it does not contain AI secrets.

Supabase PostgreSQL is the system of record. Supabase Auth supplies identity,
while application roles and row-level policies enforce access. All backend
routes are versioned under `/api/v1`.

The backend validates Supabase access tokens using the configured JWT secret or
Supabase JWKS endpoint and derives the subject from the verified token. Profile
data is accessed through Supabase REST with the user's bearer token, preserving
RLS. The admin app uses Supabase SSR cookies, middleware session refresh, and a
server-side role lookup before rendering protected pages.

The AI vision layer will expose a provider-independent interface. Recognition
outputs will contain confidence and uncertainty, while nutrition values will
come only from sourced food records.

Food composition is normalized in PostgreSQL. Search supports English and
Bangla names plus aliases; import and review workflows remain server-side.
The USDA integration is an adapter, not the source of truth, and is only
usable when a backend-only API key is configured.
