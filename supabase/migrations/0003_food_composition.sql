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
