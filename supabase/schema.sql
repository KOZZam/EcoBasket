-- EcoBasket accounts: what is kept for a signed-in person.
--
-- Run once in the Supabase dashboard: SQL Editor > New query > paste > Run.
-- Then run sync-v2.sql, which adds the row-by-row sync the app uses.
-- Every table has row level security, so a person can only ever read and
-- change their own rows, even though the app's (public) key is in the web
-- page. Deleting the account deletes all of it (on delete cascade).

-- The basket in progress, the scan history and the chosen country:
-- one row per person, replaced as a whole.
create table if not exists public.user_state (
  user_id uuid primary key references auth.users (id) on delete cascade,
  basket jsonb not null default '[]'::jsonb,
  history jsonb not null default '[]'::jsonb,
  country text,
  updated_at timestamptz not null default now()
);

-- Saved carts: the figures on the Home screen come from these.
create table if not exists public.saved_carts (
  user_id uuid not null references auth.users (id) on delete cascade,
  id text not null,
  saved_at timestamptz not null,
  shop_name text,
  items jsonb not null,
  primary key (user_id, id)
);

-- Signed-in people may use the tables (row level security below still
-- limits them to their own rows). Newer Supabase projects don't grant this
-- by default. Visitors who aren't signed in get no access at all.
grant select, insert, update, delete on public.user_state to authenticated;
grant select, insert, update, delete on public.saved_carts to authenticated;
revoke all on public.user_state, public.saved_carts from anon;

alter table public.user_state enable row level security;
alter table public.saved_carts enable row level security;

drop policy if exists "own state" on public.user_state;
create policy "own state" on public.user_state
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "own carts" on public.saved_carts;
create policy "own carts" on public.saved_carts
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- "Delete my account" in Settings: removes the person's login, and with it
-- (on delete cascade) everything above. Runs as the owner because people
-- may not touch auth.users themselves; it only ever deletes the caller.
create or replace function public.delete_my_account()
returns void
language sql
security definer
set search_path = ''
as $$
  delete from auth.users where id = auth.uid();
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
