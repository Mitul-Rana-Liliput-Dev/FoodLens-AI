# FoodLens AI

FoodLens AI is a Bangladesh-first nutrition assistant that combines food-image
recognition with sourced nutrition data. AI results are estimates and are never
presented as laboratory measurements or medical advice.

## Repository status

The repository includes the following application flows:

- `backend/`: FastAPI service with Supabase JWT verification, profile and meal APIs,
  scan analysis, and Gemini/OpenAI vision-provider adapters.
- `mobile/`: Flutter Material 3 authentication, onboarding, food search, meal scanning,
  diary, profile, and feedback flows.
- `admin/`: Next.js/TypeScript Supabase SSR console for food verification, recipes,
  bulk imports, and feedback review.
- `supabase/`: profiles plus normalized food, nutrient, source, recipe, and RLS tables.
- `docs/`: architecture, database, API, security, and deployment decisions.

AI scan analysis is disabled by default. To enable it, configure `AI_PROVIDER` as
`gemini` or `openai` and set the matching `AI_API_KEY` in the backend environment.
The scan's nutrition and portion values are estimates, not laboratory measurements
or medical advice. No invented production nutrient values are seeded.

## Prerequisites

- Python 3.11+
- Flutter stable
- Node.js 20.19+
- PostgreSQL 15+ or a Supabase project

## Configuration

Copy `.env.example` to `.env` and set values appropriate for the environment.
The backend needs `SUPABASE_URL` and `SUPABASE_ANON_KEY`; configure either
`SUPABASE_JWT_SECRET` for HS256 projects or the Supabase URL for JWKS-based
verification. Never put `SUPABASE_SERVICE_ROLE_KEY` in Flutter or browser code.
For the admin app, create `admin/.env.local` with only
`NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY`.

## Run the backend

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn app.main:app --reload
```

Open `http://127.0.0.1:8000/docs` for generated OpenAPI documentation.

## Run the admin application

```powershell
cd admin
npm install
npm run dev
```

## Run the mobile application

```powershell
cd mobile
flutter pub get
flutter run
```

## Database

Apply `supabase/migrations/0001_foundation.sql` followed by
`0002_auth_profiles.sql`, `0003_food_composition.sql`, `0004_feedback.sql`,
and `0005_scans_and_meal_logs.sql` using the Supabase SQL editor
or the Supabase CLI. Enable email confirmation in Supabase Auth for verification.
Configure Google OAuth in Supabase Auth with provider credentials and the
mobile/admin redirect URLs.

Set `USDA_API_KEY` only in the backend environment to enable the backend-only
USDA adapter. See the food-data documentation for provenance and imports.
Feedback screenshots use the private Supabase Storage bucket created by
`0004_feedback.sql`.

## Tests

```powershell
cd backend
pip install -r requirements-dev.txt
pytest
```

For mobile, run `flutter test` after installing Flutter. For admin, run
`npm run lint`, `npx tsc --noEmit`, and `npm run build`. The mobile CI job also
runs `flutter analyze`, `flutter test`, and a release web build. See
[docs/deployment.md](docs/deployment.md) for environment-specific setup.
