-- Grant schema and table privileges for Supabase PostgREST roles (RLS policies still enforce row-level isolation)
grant usage on schema public to anon, authenticated, service_role;
grant all privileges on all tables in schema public to service_role;
grant all privileges on all sequences in schema public to service_role;

-- User-owned tables (RLS restricts every row to auth.uid() = user_id or id)
grant select, insert, update, delete on table
  public.profiles,
  public.user_goals,
  public.user_allergies,
  public.user_preferences,
  public.user_consents,
  public.user_feedback,
  public.ai_analysis_feedback,
  public.food_scans,
  public.meal_logs,
  public.meal_log_items
to authenticated;

-- Food catalog & admin-managed tables (RLS restricts writes to admin/super_admin and public reads to active/verified rows)
grant select on table
  public.food_categories,
  public.food_items,
  public.food_aliases,
  public.nutrients,
  public.food_data_sources,
  public.food_source_records,
  public.food_nutrients,
  public.food_serving_sizes,
  public.recipes,
  public.recipe_ingredients
to anon, authenticated;

grant insert, update, delete on table
  public.food_categories,
  public.food_items,
  public.food_aliases,
  public.nutrients,
  public.food_data_sources,
  public.food_source_records,
  public.food_nutrients,
  public.food_serving_sizes,
  public.food_review_history,
  public.food_import_jobs,
  public.recipes,
  public.recipe_ingredients
to authenticated;

grant select on table
  public.food_review_history,
  public.food_import_jobs
to authenticated;

-- Allow the policy-compliant missing_verified_data source in meal_log_items
alter table public.meal_log_items
  drop constraint if exists meal_log_items_nutrition_source_check;

alter table public.meal_log_items
  add constraint meal_log_items_nutrition_source_check
  check (nutrition_source in ('verified_database', 'missing_verified_data', 'ai_estimate_unverified', 'manual'));
