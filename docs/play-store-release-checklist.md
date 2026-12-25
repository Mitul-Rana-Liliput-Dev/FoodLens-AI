# Android & Web Launch Checklist (January Target)

## 1. Domain & Hosting (GitHub Student Pack)
- Claim a domain and configure HTTPS subdomains:
  - `api.<domain>` -> FastAPI backend (`backend/Dockerfile`)
  - `admin.<domain>` -> Next.js admin & legal pages (`admin/`)
  - `app.<domain>` -> Flutter Web build (`mobile/build/web`)
- Add `https://admin.<domain>,https://app.<domain>` to backend `CORS_ORIGINS`.

## 2. Supabase Production Setup
- Apply `0001` through `0005` migrations.
- Verify private storage buckets `feedback-screenshots` and `meal-images` exist.
- Promote your operations account to `admin` or `super_admin` in `profiles` via SQL editor.
- Configure Google OAuth redirect URLs for both Android (`io.foodlens.app://login-callback`) and Web (`https://app.<domain>`).

## 3. Food Database Seeding
- Run `python -m scripts.seed_foods --file data/bangladeshi_foods_starter.json` or upload via `/dashboard/import`.
- Attach verified nutrient values (from USDA adapter or verified Bangladesh FCT sources) and mark verified foods as `verified`.

## 4. Play Store Compliance
- Privacy Policy URL: `https://admin.<domain>/privacy`
- Account Deletion URL: `https://admin.<domain>/account-deletion` (in-app deletion is wired to `DELETE /api/v1/auth/me`).
- Data Safety declaration: declare email, optional health/profile fields (user-consented), and meal photos (encrypted in transit, deletable).
- Generate release keystore (`keytool`) and configure `android/key.properties` before uploading `.aab` to Google Play Console.
