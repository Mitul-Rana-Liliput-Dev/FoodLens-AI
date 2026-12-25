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
