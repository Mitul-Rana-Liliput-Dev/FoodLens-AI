# Security baseline

- Secrets are server-side environment variables and are excluded from Git.
- Supabase RLS is enabled for user profiles.
- Access tokens are verified by FastAPI rather than trusting client-supplied IDs.
- Supabase Auth sessions persist in the Flutter SDK's secure platform storage.
- The admin dashboard checks the role on the server and redirects ordinary
  users to an unauthorized page.
- The database role is an enum and cannot be changed through the profile update
  policy.
- Initial super-admin provisioning will be a controlled server-side operation,
  not a public registration option.
- AI output is untrusted input and will be validated before nutrition lookup.
- Food recognition will communicate estimates and uncertainty explicitly.
- Public food queries expose only active verified records through RLS.
- Food imports are previews until an authorized administrator approves them.
- USDA credentials are backend-only and are never accepted from client requests.
- Feedback screenshots are restricted by MIME type, size, authenticated user
  folder, and a private Supabase Storage bucket.
- User feedback is not used for model training without separate explicit
  consent.

## Rate Limiting, Safe Logging & Backup Plan

- **Rate Limiting:** FastAPI enforces a sliding-window per-client request limit
  (`RATE_LIMIT_REQUESTS_PER_MINUTE`, default `120/min`) via middleware in
  `backend/app/main.py` (excluding `/api/v1/health`).
- **Safe Logging:** Request logs record only HTTP method, path, status code,
  and latency (`duration_ms`). Authorization headers, API keys, passwords,
  tokens, image bytes, and personal health fields are never logged.
- **CORS:** Wildcard (`*`) origin fallback is disabled; configure explicit
  origins via `CORS_ORIGINS`.
- **Database Backup Plan:**
  - Enable Supabase automated daily backups (and Point-in-Time Recovery when
    on a paid tier) before Beta launch.
  - Before applying any schema migration in production, export a manual
    logical backup with `pg_dump` (or Supabase CLI `supabase db dump`) to an
    encrypted off-site location with restricted access.
  - Run a quarterly restore drill into a staging project to verify that
    `profiles`, `food_items`, `food_nutrients`, `meal_logs`, and RLS policies
    restore cleanly.
