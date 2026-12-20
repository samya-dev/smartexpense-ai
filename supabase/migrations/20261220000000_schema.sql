create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  username text,
  currency text,
  locale text,
  budget_alerts_enabled boolean not null default true,
  avatar_url text,
  updated_at timestamptz not null default now()
);

create table if not exists public.expenses (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  description text not null,
  amount_mad numeric not null check (amount_mad >= 0),
  category text not null,
  expense_date timestamptz not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.monthly_budgets (
  user_id uuid not null references auth.users(id) on delete cascade,
  month_key text not null,
  limit_mad numeric not null check (limit_mad >= 0),
  updated_at timestamptz not null default now(),
  primary key (user_id, month_key)
);

create table if not exists public.category_caps (
  user_id uuid not null references auth.users(id) on delete cascade,
  category text not null,
  cap_mad numeric not null check (cap_mad >= 0),
  updated_at timestamptz not null default now(),
  primary key (user_id, category)
);

create table if not exists public.savings_goals (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  target_mad numeric not null check (target_mad >= 0),
  saved_mad numeric not null default 0 check (saved_mad >= 0),
  is_completed boolean not null default false,
  is_archived boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists expenses_user_id_expense_date_idx
  on public.expenses (user_id, expense_date desc);
create index if not exists monthly_budgets_user_month_idx
  on public.monthly_budgets (user_id, month_key);
create index if not exists category_caps_user_id_idx
  on public.category_caps (user_id);
create index if not exists savings_goals_user_id_created_at_idx
  on public.savings_goals (user_id, created_at desc);

alter table public.profiles enable row level security;
alter table public.expenses enable row level security;
alter table public.monthly_budgets enable row level security;
alter table public.category_caps enable row level security;
alter table public.savings_goals enable row level security;

create policy "profiles_own_row"
  on public.profiles
  for all
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

create policy "expenses_own_rows"
  on public.expenses
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "monthly_budgets_own_rows"
  on public.monthly_budgets
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "category_caps_own_rows"
  on public.category_caps
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "savings_goals_own_rows"
  on public.savings_goals
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

grant select, insert, update, delete on public.profiles to authenticated;
grant select, insert, update, delete on public.expenses to authenticated;
grant select, insert, update, delete on public.monthly_budgets to authenticated;
grant select, insert, update, delete on public.category_caps to authenticated;
grant select, insert, update, delete on public.savings_goals to authenticated;

-- Storage bucket & per-user RLS policies for profile photos
insert into storage.buckets (id, name, public)
values ('profile_photos', 'profile_photos', false)
on conflict (id) do nothing;

drop policy if exists "profile_photos_own_folder" on storage.objects;
create policy "profile_photos_own_folder"
  on storage.objects
  for all
  to authenticated
  using (
    bucket_id = 'profile_photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'profile_photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
