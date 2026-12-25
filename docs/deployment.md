# Deployment

## Local

1. Copy `.env.example` to `.env` (and create `admin/.env.local` for the admin console).
2. Connect a Supabase project and apply migrations under `supabase/migrations/` in order:
   - `0001_foundation.sql`
   - `0002_auth_profiles.sql`
   - `0003_food_composition.sql`
   - `0004_feedback.sql`
   - `0005_scans_and_meal_logs.sql`
3. Optionally seed the starter Bangladeshi food catalog from `backend/`:
   ```bash
   python -m scripts.seed_foods --file data/bangladeshi_foods_starter.json
   ```
4. Run locally with Docker Compose (`docker compose up --build`) or run `backend`, `admin`, and `mobile` individually.

## Supabase Auth & Storage

Enable the Email provider (and Google under Authentication > Providers) and register callback URLs for each environment. Use the project URL and public anon key in Flutter build defines (`SUPABASE_URL`, `SUPABASE_ANON_KEY`) and `admin/.env.local`; keep `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_JWT_SECRET`, `AI_API_KEY`, and `USDA_API_KEY` only in backend deployment secrets.

## Production Hosting (GitHub Student Pack Friendly)

- **Backend API (`backend/Dockerfile`):** Deploy to DigitalOcean App Platform (see `.do/app.yaml`), Azure Container Apps, or any Docker host. Configure `AI_PROVIDER=gemini` (or `openai`), `AI_API_KEY`, `CORS_ORIGINS`, and Supabase secrets.
- **Admin Console & Legal Pages (`admin/`):** Deploy to Vercel (root directory `admin`) or via `admin/Dockerfile`. Public Play Store compliance routes are served at `/privacy` and `/account-deletion`.
- **Flutter Web & Android (`mobile/`):** Use `.github/workflows/android-release.yml` with repository secrets (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `API_BASE_URL`) to build signed/unsigned `.apk`, Play Store `.aab`, and Flutter Web release artifacts.
