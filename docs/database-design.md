# Database design

The foundation migration creates `profiles`, keyed to `auth.users`, with a
server-controlled `app_role` enum. Migration `0002_auth_profiles.sql` adds
`user_goals`, `user_allergies`, `user_preferences`, and `user_consents`, each
with UUID keys, timestamps, indexes, update triggers, and RLS.

Every user-owned table uses the authenticated user ID as an ownership key and
enables RLS. Admin access uses a server-verified role, never a client-editable
field. Nutrient records will retain source and provenance metadata.

Migration `0003_food_composition.sql` adds normalized categories, foods,
aliases, nutrients, nutrient values, sources, source records, serving sizes,
recipes, recipe ingredients, review history, and import jobs. Public RLS only
exposes active verified foods and verified nutrient values. Admin RLS uses a
security-definer role check. Food values are relational rather than a nutrient
JSON blob, and household serving weights are nullable unless verified.

Migration `0004_feedback.sql` adds private `user_feedback` and
`ai_analysis_feedback` tables. The latter preserves original analysis output
separately from user corrections. Feedback RLS scopes normal users to their
own rows and uses the existing server-verified admin role for moderation.
