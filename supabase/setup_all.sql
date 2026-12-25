-- === supabase/migrations/0001_foundation.sql ===
create extension if not exists "pgcrypto";

create type public.app_role as enum ('user', 'admin', 'super_admin');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  preferred_language text not null default 'en' check (preferred_language in ('en', 'bn')),
  role public.app_role not null default 'user',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

create policy "Users can view their own profile"
  on public.profiles for select
  using (auth.uid() = id);

create policy "Users can update their own profile"
  on public.profiles for update
  using (auth.uid() = id)
  with check (auth.uid() = id);

create function public.prevent_profile_role_change()
returns trigger
language plpgsql
as $$
begin
  if new.role is distinct from old.role then
    raise exception 'Profile roles are managed by a server-side operation';
  end if;
  return new;
end;
$$;

create trigger prevent_profile_role_change
  before update on public.profiles
  for each row execute procedure public.prevent_profile_role_change();

create function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.profiles (id) values (new.id);
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- === supabase/migrations/0002_auth_profiles.sql ===
create table public.user_goals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  activity_level text check (activity_level in ('sedentary', 'lightly_active', 'moderately_active', 'very_active', 'extra_active')),
  dietary_goal text check (dietary_goal in ('maintain', 'lose_gradually', 'gain_gradually', 'healthy_eating')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles
  add column if not exists date_of_birth date,
  add column if not exists height_cm numeric(5, 2) check (height_cm > 0 and height_cm <= 300),
  add column if not exists current_weight_kg numeric(6, 2) check (current_weight_kg > 0 and current_weight_kg <= 500),
  add column if not exists goal_weight_kg numeric(6, 2) check (goal_weight_kg > 0 and goal_weight_kg <= 500),
  add column if not exists country text;

create table public.user_allergies (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  allergies text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.user_preferences (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  dietary_preference text check (dietary_preference in ('vegetarian', 'non_vegetarian', 'vegan', 'other')),
  food_preferences text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.user_consents (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  consent_type text not null check (consent_type in ('health_data', 'terms', 'privacy')),
  granted boolean not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, consent_type)
);

create index user_consents_user_id_idx on public.user_consents(user_id);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

do $$
declare
  table_name text;
begin
  foreach table_name in array array['profiles', 'user_goals', 'user_allergies', 'user_preferences', 'user_consents']
  loop
    execute format('drop trigger if exists set_updated_at on public.%I', table_name);
    execute format('create trigger set_updated_at before update on public.%I for each row execute procedure public.set_updated_at()', table_name);
  end loop;
end;
$$;

alter table public.user_goals enable row level security;
alter table public.user_allergies enable row level security;
alter table public.user_preferences enable row level security;
alter table public.user_consents enable row level security;

create policy "Users manage their own goals"
  on public.user_goals for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "Users manage their own allergies"
  on public.user_allergies for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "Users manage their own preferences"
  on public.user_preferences for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "Users manage their own consents"
  on public.user_consents for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- === supabase/migrations/0003_food_composition.sql ===
create type public.food_verification_status as enum ('draft', 'pending_review', 'verified', 'rejected', 'archived');
create type public.food_type as enum ('single_ingredient', 'prepared_food', 'mixed_dish', 'beverage');
create type public.food_state as enum ('raw', 'cooked', 'dried', 'fresh', 'processed', 'other');
create type public.serving_unit as enum ('gram', 'kilogram', 'milliliter', 'liter', 'cup', 'bowl', 'piece', 'slice', 'spoon', 'tablespoon', 'teaspoon');

create table public.food_categories (
  id uuid primary key default gen_random_uuid(),
  name_en text not null unique,
  name_bn text not null,
  description_en text,
  description_bn text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.food_items (
  id uuid primary key default gen_random_uuid(),
  category_id uuid not null references public.food_categories(id),
  name_en text not null,
  name_bn text not null,
  description_en text,
  description_bn text,
  scientific_name text,
  food_type public.food_type not null,
  food_state public.food_state not null,
  cooking_method text,
  edible_portion_percentage numeric(5, 2) check (edible_portion_percentage > 0 and edible_portion_percentage <= 100),
  verification_status public.food_verification_status not null default 'draft',
  is_active boolean not null default true,
  created_by uuid references auth.users(id),
  updated_by uuid references auth.users(id),
  verified_by uuid references auth.users(id),
  verified_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (name_en, food_state, cooking_method)
);

create index food_items_category_idx on public.food_items(category_id);
create index food_items_status_idx on public.food_items(verification_status);
create index food_items_state_idx on public.food_items(food_state);
create index food_items_name_en_idx on public.food_items using gin (to_tsvector('simple', name_en));
create index food_items_name_bn_idx on public.food_items using gin (to_tsvector('simple', name_bn));

create table public.food_aliases (
  id uuid primary key default gen_random_uuid(),
  food_id uuid not null references public.food_items(id) on delete cascade,
  alias text not null,
  language text not null check (language in ('en', 'bn')),
  normalized_alias text not null,
  unique (food_id, normalized_alias)
);
create index food_aliases_search_idx on public.food_aliases using gin (to_tsvector('simple', alias));

create table public.nutrients (
  id uuid primary key default gen_random_uuid(),
  name_en text not null unique,
  name_bn text not null,
  nutrient_code text not null unique,
  unit text not null,
  description text,
  created_at timestamptz not null default now()
);

create table public.food_data_sources (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  provider text not null,
  reference_url text,
  license text,
  publication_or_retrieval_date date,
  permitted_usage text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.food_source_records (
  id uuid primary key default gen_random_uuid(),
  data_source_id uuid not null references public.food_data_sources(id),
  source_record_id text not null,
  original_name text,
  original_values jsonb not null default '{}'::jsonb,
  transformations text,
  unique (data_source_id, source_record_id)
);

create table public.food_nutrients (
  id uuid primary key default gen_random_uuid(),
  food_id uuid not null references public.food_items(id) on delete cascade,
  nutrient_id uuid not null references public.nutrients(id),
  value_per_100g numeric(12, 4) check (value_per_100g is null or value_per_100g >= 0),
  edible_weight_basis text not null default 'per 100g edible portion',
  data_source_id uuid references public.food_data_sources(id),
  source_record_id uuid references public.food_source_records(id),
  data_quality text not null default 'unreported' check (data_quality in ('complete', 'partial', 'unreported')),
  verification_status public.food_verification_status not null default 'draft',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (food_id, nutrient_id)
);

create table public.food_serving_sizes (
  id uuid primary key default gen_random_uuid(),
  food_id uuid not null references public.food_items(id) on delete cascade,
  label_en text not null,
  label_bn text not null,
  unit public.serving_unit not null,
  quantity numeric(10, 3) not null check (quantity > 0),
  grams_equivalent numeric(10, 3) check (grams_equivalent is null or grams_equivalent > 0),
  is_verified_weight boolean not null default false,
  created_at timestamptz not null default now(),
  unique (food_id, label_en, quantity, unit)
);

create table public.food_review_history (
  id uuid primary key default gen_random_uuid(),
  food_id uuid not null references public.food_items(id) on delete cascade,
  reviewer_id uuid not null references auth.users(id),
  previous_status public.food_verification_status,
  new_status public.food_verification_status not null,
  reviewer_notes text,
  previous_values jsonb,
  updated_values jsonb,
  created_at timestamptz not null default now()
);

create table public.food_import_jobs (
  id uuid primary key default gen_random_uuid(),
  uploaded_by uuid not null references auth.users(id),
  file_name text not null,
  file_format text not null check (file_format in ('csv', 'json')),
  status text not null default 'preview' check (status in ('preview', 'approved', 'rejected', 'failed')),
  preview jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.recipes (
  id uuid primary key default gen_random_uuid(),
  name_en text not null,
  name_bn text not null,
  preparation_method text,
  cooking_method text,
  yield_weight_g numeric(12, 3) check (yield_weight_g is null or yield_weight_g > 0),
  servings numeric(10, 2) check (servings is null or servings > 0),
  verification_status public.food_verification_status not null default 'draft',
  created_by uuid references auth.users(id),
  updated_by uuid references auth.users(id),
  verified_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.recipe_ingredients (
  id uuid primary key default gen_random_uuid(),
  recipe_id uuid not null references public.recipes(id) on delete cascade,
  food_id uuid not null references public.food_items(id),
  quantity_g numeric(12, 3) not null check (quantity_g > 0),
  notes text,
  unique (recipe_id, food_id)
);

insert into public.food_categories (name_en, name_bn) values
  ('Rice and grains', 'চাল ও শস্য'),
  ('Fish and seafood', 'মাছ ও সামুদ্রিক খাবার'),
  ('Meat and poultry', 'মাংস ও পোলট্রি'),
  ('Eggs', 'ডিম'),
  ('Milk and dairy', 'দুধ ও দুগ্ধজাত'),
  ('Lentils and pulses', 'ডাল ও শিমজাতীয়'),
  ('Vegetables', 'সবজি'),
  ('Fruits', 'ফল'),
  ('Nuts and seeds', 'বাদাম ও বীজ'),
  ('Cooking oils and fats', 'তেল ও চর্বি'),
  ('Spices and herbs', 'মসলা ও ভেষজ'),
  ('Breads and bakery', 'রুটি ও বেকারি'),
  ('Traditional Bangladeshi foods', 'বাংলাদেশি ঐতিহ্যবাহী খাবার'),
  ('Snacks and street foods', 'নাশতা ও স্ট্রিট ফুড'),
  ('Beverages', 'পানীয়'),
  ('Desserts and sweets', 'মিষ্টান্ন'),
  ('Mixed dishes', 'মিশ্র খাবার')
on conflict (name_en) do nothing;

create or replace function public.is_food_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role in ('admin', 'super_admin')
  );
$$;

alter table public.food_categories enable row level security;
alter table public.food_items enable row level security;
alter table public.food_aliases enable row level security;
alter table public.nutrients enable row level security;
alter table public.food_data_sources enable row level security;
alter table public.food_source_records enable row level security;
alter table public.food_nutrients enable row level security;
alter table public.food_serving_sizes enable row level security;
alter table public.food_review_history enable row level security;
alter table public.food_import_jobs enable row level security;
alter table public.recipes enable row level security;
alter table public.recipe_ingredients enable row level security;

create policy "Anyone can view active food categories" on public.food_categories for select using (true);
create policy "Anyone can view verified foods" on public.food_items for select using (is_active and verification_status = 'verified');
create policy "Anyone can view verified food aliases" on public.food_aliases for select using (exists (select 1 from public.food_items f where f.id = food_id and f.is_active and f.verification_status = 'verified'));
create policy "Anyone can view nutrients" on public.nutrients for select using (true);
create policy "Anyone can view permitted sources" on public.food_data_sources for select using (true);
create policy "Anyone can view verified nutrient values" on public.food_nutrients for select using (verification_status = 'verified');
create policy "Anyone can view verified servings" on public.food_serving_sizes for select using (exists (select 1 from public.food_items f where f.id = food_id and f.is_active and f.verification_status = 'verified'));
create policy "Admins manage food categories" on public.food_categories for all using (public.is_food_admin()) with check (public.is_food_admin());
create policy "Admins manage foods" on public.food_items for all using (public.is_food_admin()) with check (public.is_food_admin());
create policy "Admins manage aliases" on public.food_aliases for all using (public.is_food_admin()) with check (public.is_food_admin());
create policy "Admins manage nutrients" on public.nutrients for all using (public.is_food_admin()) with check (public.is_food_admin());
create policy "Admins manage sources" on public.food_data_sources for all using (public.is_food_admin()) with check (public.is_food_admin());
create policy "Admins manage source records" on public.food_source_records for all using (public.is_food_admin()) with check (public.is_food_admin());
create policy "Admins manage food nutrients" on public.food_nutrients for all using (public.is_food_admin()) with check (public.is_food_admin());
create policy "Admins manage servings" on public.food_serving_sizes for all using (public.is_food_admin()) with check (public.is_food_admin());
create policy "Admins view reviews" on public.food_review_history for select using (public.is_food_admin());
create policy "Admins create reviews" on public.food_review_history for insert with check (public.is_food_admin());
create policy "Admins manage imports" on public.food_import_jobs for all using (public.is_food_admin()) with check (public.is_food_admin());
create policy "Anyone can view verified recipes" on public.recipes for select using (verification_status = 'verified');
create policy "Anyone can view verified recipe ingredients" on public.recipe_ingredients for select using (exists (select 1 from public.recipes r where r.id = recipe_id and r.verification_status = 'verified'));
create policy "Admins manage recipes" on public.recipes for all using (public.is_food_admin()) with check (public.is_food_admin());
create policy "Admins manage recipe ingredients" on public.recipe_ingredients for all using (public.is_food_admin()) with check (public.is_food_admin());

do $$
declare table_name text;
begin
  foreach table_name in array array['food_categories','food_items','food_data_sources','food_nutrients','food_import_jobs','recipes']
  loop
    execute format('drop trigger if exists set_updated_at on public.%I', table_name);
    execute format('create trigger set_updated_at before update on public.%I for each row execute procedure public.set_updated_at()', table_name);
  end loop;
end;
$$;

-- === supabase/migrations/0004_feedback.sql ===
create type public.feedback_category as enum (
  'general',
  'bug',
  'feature_request',
  'ui_ux',
  'food_recognition',
  'nutrition',
  'portion_estimate',
  'performance'
);

create type public.feedback_priority as enum ('low', 'normal', 'high', 'urgent');
create type public.feedback_status as enum ('submitted', 'under_review', 'in_progress', 'resolved', 'declined');
create type public.analysis_feedback_outcome as enum ('accurate', 'partially_accurate', 'incorrect');

create table public.user_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  category public.feedback_category not null,
  rating smallint check (rating is null or rating between 1 and 5),
  subject text not null check (char_length(subject) between 1 and 160),
  description text not null check (char_length(description) between 1 and 5000),
  priority public.feedback_priority not null default 'normal',
  related_scan_id uuid,
  screenshot_reference text,
  status public.feedback_status not null default 'submitted',
  admin_response text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  resolved_at timestamptz
);

create index user_feedback_user_idx on public.user_feedback(user_id, created_at desc);
create index user_feedback_status_idx on public.user_feedback(status, created_at desc);
create index user_feedback_category_idx on public.user_feedback(category);

create table public.ai_analysis_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  scan_id uuid,
  outcome public.analysis_feedback_outcome not null,
  problem_types text[] not null default '{}',
  correction text,
  original_result jsonb not null,
  created_at timestamptz not null default now()
);

create index ai_analysis_feedback_user_idx on public.ai_analysis_feedback(user_id, created_at desc);
create index ai_analysis_feedback_problem_idx on public.ai_analysis_feedback using gin(problem_types);

alter table public.user_feedback enable row level security;
alter table public.ai_analysis_feedback enable row level security;

create policy "Users manage their own feedback"
  on public.user_feedback for insert with check (auth.uid() = user_id);
create policy "Users view their own feedback"
  on public.user_feedback for select using (auth.uid() = user_id);
create policy "Users add information to their feedback"
  on public.user_feedback for update
  using (auth.uid() = user_id and status in ('submitted', 'under_review', 'in_progress'))
  with check (auth.uid() = user_id);
create policy "Admins manage feedback"
  on public.user_feedback for all using (public.is_food_admin()) with check (public.is_food_admin());

create policy "Users submit their own analysis feedback"
  on public.ai_analysis_feedback for insert with check (auth.uid() = user_id);
create policy "Users view their own analysis feedback"
  on public.ai_analysis_feedback for select using (auth.uid() = user_id);
create policy "Admins view analysis feedback"
  on public.ai_analysis_feedback for select using (public.is_food_admin());

drop trigger if exists set_updated_at on public.user_feedback;
create trigger set_updated_at before update on public.user_feedback
  for each row execute procedure public.set_updated_at();

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('feedback-screenshots', 'feedback-screenshots', false, 5242880, array['image/png', 'image/jpeg', 'image/webp'])
on conflict (id) do nothing;

create policy "Users upload feedback screenshots to their folder"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'feedback-screenshots'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

create policy "Users view their feedback screenshots"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'feedback-screenshots'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

-- === supabase/migrations/0005_scans_and_meal_logs.sql ===
alter table public.profiles
  add column if not exists gender text check (gender in ('male', 'female', 'other'));

alter table public.user_goals
  add column if not exists daily_calorie_target integer check (daily_calorie_target is null or (daily_calorie_target >= 800 and daily_calorie_target <= 10000)),
  add column if not exists protein_target_g numeric(6, 1) check (protein_target_g is null or protein_target_g >= 0),
  add column if not exists carbs_target_g numeric(6, 1) check (carbs_target_g is null or carbs_target_g >= 0),
  add column if not exists fat_target_g numeric(6, 1) check (fat_target_g is null or fat_target_g >= 0),
  add column if not exists fiber_target_g numeric(6, 1) check (fiber_target_g is null or fiber_target_g >= 0);

insert into public.nutrients (name_en, name_bn, nutrient_code, unit, description) values
  ('Energy', 'ক্যালোরি', 'ENERC_KCAL', 'kcal', 'Total food energy in kilocalories'),
  ('Protein', 'প্রোটিন', 'PROCNT', 'g', 'Total protein'),
  ('Carbohydrate', 'শর্করা', 'CHOCDF', 'g', 'Total carbohydrate by difference'),
  ('Total Fat', 'চর্বি', 'FAT', 'g', 'Total lipid (fat)'),
  ('Dietary Fiber', 'আঁশ', 'FIBTG', 'g', 'Total dietary fiber'),
  ('Total Sugars', 'চিনি', 'SUGAR', 'g', 'Total sugars'),
  ('Sodium', 'সোডিয়াম', 'NA', 'mg', 'Sodium')
on conflict (nutrient_code) do nothing;

create table public.food_scans (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  image_reference text,
  ai_provider text not null,
  ai_model text,
  status text not null default 'completed' check (status in ('completed', 'failed', 'no_food_detected')),
  recognized_items jsonb not null default '[]'::jsonb,
  nutrition_summary jsonb not null default '{}'::jsonb,
  allergy_warnings jsonb not null default '[]'::jsonb,
  overall_confidence numeric(4, 3) check (overall_confidence is null or (overall_confidence >= 0 and overall_confidence <= 1)),
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index food_scans_user_idx on public.food_scans(user_id, created_at desc);

create table public.meal_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  scan_id uuid references public.food_scans(id) on delete set null,
  meal_type text not null check (meal_type in ('breakfast', 'lunch', 'dinner', 'snack')),
  meal_date date not null default current_date,
  logged_at timestamptz not null default now(),
  notes text check (notes is null or char_length(notes) <= 1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index meal_logs_user_date_idx on public.meal_logs(user_id, meal_date desc, logged_at desc);

create table public.meal_log_items (
  id uuid primary key default gen_random_uuid(),
  meal_log_id uuid not null references public.meal_logs(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  food_id uuid references public.food_items(id) on delete set null,
  recipe_id uuid references public.recipes(id) on delete set null,
  food_name_en text not null check (char_length(food_name_en) between 1 and 200),
  food_name_bn text,
  serving_label text,
  grams numeric(10, 2) not null check (grams > 0 and grams <= 20000),
  calories_kcal numeric(10, 2) not null default 0 check (calories_kcal >= 0),
  protein_g numeric(10, 2) not null default 0 check (protein_g >= 0),
  carbs_g numeric(10, 2) not null default 0 check (carbs_g >= 0),
  fat_g numeric(10, 2) not null default 0 check (fat_g >= 0),
  fiber_g numeric(10, 2) not null default 0 check (fiber_g >= 0),
  nutrition_source text not null default 'manual' check (nutrition_source in ('verified_database', 'ai_estimate_unverified', 'manual')),
  confidence numeric(4, 3) check (confidence is null or (confidence >= 0 and confidence <= 1)),
  created_at timestamptz not null default now()
);

create index meal_log_items_meal_idx on public.meal_log_items(meal_log_id);
create index meal_log_items_user_idx on public.meal_log_items(user_id, created_at desc);

alter table public.food_scans enable row level security;
alter table public.meal_logs enable row level security;
alter table public.meal_log_items enable row level security;

create policy "Users manage their own food scans"
  on public.food_scans for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "Users manage their own meal logs"
  on public.meal_logs for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "Users manage their own meal log items"
  on public.meal_log_items for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

do $$
declare
  table_name text;
begin
  foreach table_name in array array['food_scans', 'meal_logs']
  loop
    execute format('drop trigger if exists set_updated_at on public.%I', table_name);
    execute format('create trigger set_updated_at before update on public.%I for each row execute procedure public.set_updated_at()', table_name);
  end loop;
end;
$$;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('meal-images', 'meal-images', false, 8388608, array['image/png', 'image/jpeg', 'image/webp'])
on conflict (id) do nothing;

create policy "Users upload meal images to their folder"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'meal-images'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

create policy "Users view their meal images"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'meal-images'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

create policy "Users delete their meal images"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'meal-images'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );
