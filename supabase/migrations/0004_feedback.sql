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
