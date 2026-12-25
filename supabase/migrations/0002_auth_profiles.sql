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
