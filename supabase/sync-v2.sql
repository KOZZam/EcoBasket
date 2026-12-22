-- EcoBasket account sync, version 2.
--
-- Run once in the Supabase dashboard (SQL Editor > New query > paste > Run),
-- before the app version that uses it is published. Running it again, before
-- or after the publish, changes nothing. Running it only adds: no table,
-- column or row is removed or changed, and user_state and saved_carts keep
-- working for app versions that are still open in a browser tab.
--
-- What it adds:
-- - sync_entries: one row per basket item, scan, saved cart, the country and
--   each past year's total. A deleted thing keeps its row with value null, so
--   every device learns that it was deleted.
-- - rev: a number from one sequence, given by the server on every write. A
--   device asks for "rows with rev above the last one I saw", so it gets only
--   what changed. Device clocks play no part.
-- - sync_push(changes): writes a device's changes in one request and decides
--   conflicts (see sync_resolve). It also folds the carts of past years into
--   one total per year and deletes the scans of past years.
-- - sync_clear(): "Clear my data". Marks every row of the person as deleted
--   and removes their rows from user_state and saved_carts.
-- - Triggers on user_state and saved_carts, so changes from an older app
--   version reach sync_entries.
-- - A one-time copy of user_state and saved_carts into sync_entries.
--
-- Row level security is the same as for the other tables: a signed-in person
-- reads and writes only their own rows. The functions run with the rights of
-- the person who calls them (no security definer).

begin;

create sequence if not exists public.sync_rev;

create table if not exists public.sync_entries (
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null
    check (kind in ('basket', 'scan', 'cart', 'country', 'year')),
  key text not null,
  -- The item as the app stores it; null once deleted.
  value jsonb,
  rev bigint not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, kind, key)
);

create index if not exists sync_entries_user_rev
  on public.sync_entries (user_id, rev);

grant select, insert, update, delete on public.sync_entries to authenticated;
grant usage on sequence public.sync_rev to authenticated;
revoke all on public.sync_entries from anon;
revoke all on sequence public.sync_rev from anon;

alter table public.sync_entries enable row level security;

drop policy if exists "own entries" on public.sync_entries;
create policy "own entries" on public.sync_entries
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Every write gets the next rev. The lock makes one person's writes take
-- turns, so their revs are committed in order and a device that saw rev N
-- never misses a row with a smaller rev that commits later.
create or replace function public.sync_stamp()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  -- The one-time copy below writes every account in one transaction, while
  -- no app version can push yet; one lock per account there could fill
  -- the server's lock table.
  if current_setting('ecobasket.sync_copy', true) is distinct from 'on' then
    perform pg_advisory_xact_lock(hashtextextended(new.user_id::text, 0));
  end if;
  new.rev := nextval('public.sync_rev');
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists sync_entries_stamp on public.sync_entries;
create trigger sync_entries_stamp
  before insert or update on public.sync_entries
  for each row execute function public.sync_stamp();

-- The year of a date the app wrote, such as "2026-12-22T17:28:49.102614".
-- The app writes the person's local time, so this is their local year.
create or replace function public.sync_year(stamp text)
returns int
language sql
immutable
set search_path = ''
as $$
  select case when stamp ~ '^\d{4}-' then left(stamp, 4)::int end;
$$;

-- How many of a basket item: BasketItem.fromJson reads a missing quantity
-- as 1.
create or replace function public.sync_quantity(item jsonb)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select case
    when jsonb_typeof(item -> 'quantity') = 'number'
      then (item ->> 'quantity')::numeric
    else 1
  end;
$$;

-- True when the app can read the cart (SavedCart.fromJson). Only such carts
-- are folded into a year's total: the app leaves an unreadable cart out of
-- its figures, so folding it would change them.
create or replace function public.sync_cart_readable(cart jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(
    jsonb_typeof(cart) = 'object'
      and jsonb_typeof(cart -> 'id') = 'string'
      and public.sync_year(cart ->> 'saved_at') is not null
      and jsonb_typeof(cart -> 'items') = 'array'
      and not exists (
        select 1
        from jsonb_array_elements(
          case when jsonb_typeof(cart -> 'items') = 'array'
            then cart -> 'items' else '[]'::jsonb end) as i(item)
        where jsonb_typeof(item) is distinct from 'object'
          or jsonb_typeof(item -> 'product') is distinct from 'object'
          or jsonb_typeof(item -> 'product' -> 'barcode')
            is distinct from 'string'
          or jsonb_typeof(item -> 'product' -> 'name')
            is distinct from 'string'
          or (jsonb_typeof(item -> 'quantity') = 'number'
            and (item ->> 'quantity') !~ '^-?\d{1,15}$')
          or jsonb_typeof(item -> 'quantity') not in ('number', 'null')
      ),
    false);
$$;

-- Two year totals added up: {"a": 3, "unknown": 1} + {"a": 1}.
create or replace function public.sync_add_grades(a jsonb, b jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce(jsonb_object_agg(grade, total), '{}'::jsonb)
  from (
    select grade, sum(n::numeric) as total
    from (
      select * from jsonb_each_text(coalesce(a, '{}'::jsonb))
      union all
      select * from jsonb_each_text(coalesce(b, '{}'::jsonb))
    ) as both_totals(grade, n)
    group by grade
  ) as sums;
$$;

-- The value to keep when a device changed a row without knowing the row's
-- latest value. The app has the same rule in lib/services/sync_rules.dart.
-- - A deletion wins.
-- - Basket: the higher quantity wins.
-- - Scan: the newer scan wins.
-- - Country: the change that reaches the server last wins.
-- - Cart and year: they don't change once written, so the stored one stays.
create or replace function public.sync_resolve(
  entry_kind text, current_value jsonb, incoming jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case
    when current_value is null or incoming is null then null
    when entry_kind = 'basket' then
      case when public.sync_quantity(incoming)
          > public.sync_quantity(current_value)
        then incoming else current_value end
    when entry_kind = 'scan' then
      -- A missing time compares as the text "null", as in the app.
      case when coalesce(incoming ->> 'scanned_at', 'null') collate "C"
          > coalesce(current_value ->> 'scanned_at', 'null') collate "C"
        then incoming else current_value end
    when entry_kind = 'country' then incoming
    else current_value
  end;
$$;

-- Writes one row that an older app version sent, as a change made without
-- knowing the latest value.
create or replace function public.sync_merge(
  p_owner uuid, p_kind text, p_key text, p_value jsonb)
returns void
language plpgsql
set search_path = ''
as $$
declare
  cur public.sync_entries;
  merged jsonb;
begin
  if p_key is null or p_value is null then
    return;
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_owner::text, 0));
  select * into cur from public.sync_entries e
  where e.user_id = p_owner and e.kind = p_kind and e.key = p_key;
  if not found then
    insert into public.sync_entries (user_id, kind, key, value)
    values (p_owner, p_kind, p_key, p_value);
    return;
  end if;
  merged := public.sync_resolve(p_kind, cur.value, p_value);
  if merged is distinct from cur.value then
    update public.sync_entries e set value = merged
    where e.user_id = p_owner and e.kind = p_kind and e.key = p_key;
  end if;
end;
$$;

-- Once a year is over: each readable cart of that year is added to the
-- year's total (kind 'year', key '2026') and deleted, and each scan of that
-- year is deleted. "Over" is 12:00 UTC on 1 January, when the new year has
-- begun in every time zone. Every Home screen figure stays the same: the app
-- adds the year totals to "Since you started".
create or replace function public.sync_archive()
returns void
language plpgsql
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  this_year int :=
    extract(year from (now() at time zone 'utc') - interval '12 hours');
  t record;
begin
  if me is null then
    raise exception 'not signed in';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(me::text, 0));

  update public.sync_entries e set value = null
  where e.user_id = me and e.kind = 'scan' and e.value is not null
    and public.sync_year(e.value ->> 'scanned_at') < this_year;

  -- A cart without items still makes its year's total, with no grades: the
  -- left join keeps it, and the filter leaves its null grade out.
  for t in
    select counts.year, coalesce(
      jsonb_object_agg(counts.grade, counts.n)
        filter (where counts.grade is not null),
      '{}'::jsonb) as grades
    from (
      select public.sync_year(e.value ->> 'saved_at') as year,
        case when i.item is not null then
          coalesce(i.item -> 'product' ->> 'green_score', 'unknown')
        end as grade,
        sum(public.sync_quantity(i.item)) as n
      from public.sync_entries e
      left join lateral jsonb_array_elements(
        case when jsonb_typeof(e.value -> 'items') = 'array'
          then e.value -> 'items' else '[]'::jsonb end) as i(item) on true
      where e.user_id = me and e.kind = 'cart'
        and public.sync_cart_readable(e.value)
        and public.sync_year(e.value ->> 'saved_at') < this_year
      group by 1, 2
    ) as counts
    group by counts.year
  loop
    insert into public.sync_entries as s (user_id, kind, key, value)
    values (me, 'year', t.year::text, jsonb_build_object('grades', t.grades))
    on conflict (user_id, kind, key) do update
      set value = jsonb_build_object('grades', public.sync_add_grades(
        s.value -> 'grades', excluded.value -> 'grades'));
  end loop;

  update public.sync_entries e set value = null
  where e.user_id = me and e.kind = 'cart'
    and public.sync_cart_readable(e.value)
    and public.sync_year(e.value ->> 'saved_at') < this_year;
end;
$$;

-- A device's changes, in one request:
-- [{"kind": "basket", "key": "4000001", "value": {...} or null,
--   "base": the rev the device last saw for this row, or null}]
--
-- When base is the row's current rev, the device saw the latest value and its
-- change replaces it. Otherwise sync_resolve decides. A deleted cart stays
-- deleted. Returns the stored rows for the changed keys, with their revs.
-- With no changes, it only folds past years (see sync_archive).
create or replace function public.sync_push(changes jsonb)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  c jsonb;
  incoming jsonb;
  cur public.sync_entries;
  answer jsonb;
begin
  if me is null then
    raise exception 'not signed in';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(me::text, 0));
  for c in select x.value from jsonb_array_elements(changes) as x loop
    incoming := nullif(c -> 'value', 'null'::jsonb);
    select * into cur from public.sync_entries e
    where e.user_id = me and e.kind = c ->> 'kind' and e.key = c ->> 'key';
    if not found then
      insert into public.sync_entries (user_id, kind, key, value)
      values (me, c ->> 'kind', c ->> 'key', incoming);
    else
      if cur.rev is distinct from (c ->> 'base')::bigint
          or (cur.kind = 'cart' and cur.value is null) then
        incoming := public.sync_resolve(cur.kind, cur.value, incoming);
      end if;
      if incoming is distinct from cur.value then
        update public.sync_entries e set value = incoming
        where e.user_id = me and e.kind = cur.kind and e.key = cur.key;
      end if;
    end if;
  end loop;

  perform public.sync_archive();

  select coalesce(jsonb_agg(jsonb_build_object(
      'kind', e.kind, 'key', e.key, 'value', e.value, 'rev', e.rev)),
    '[]'::jsonb)
  into answer
  from public.sync_entries e
  where e.user_id = me
    and (e.kind, e.key) in (
      select x.value ->> 'kind', x.value ->> 'key'
      from jsonb_array_elements(changes) as x);
  return answer;
end;
$$;

-- "Clear my data": removes the signed-in person's rows from user_state and
-- saved_carts, and marks every row of theirs in sync_entries as deleted, rows
-- this app version can't read included. Each of those gets a new rev, so
-- every device learns of it. Returns the sync_entries rows.
create or replace function public.sync_clear()
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  answer jsonb;
begin
  if me is null then
    raise exception 'not signed in';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(me::text, 0));
  -- Before the update below: deleting a cart fires saved_carts_deleted, which
  -- gives its row a new rev.
  delete from public.user_state s where s.user_id = me;
  delete from public.saved_carts c where c.user_id = me;
  with cleared as (
    update public.sync_entries e set value = null
    where e.user_id = me
    returning e.kind, e.key, e.rev
  )
  select coalesce(jsonb_agg(jsonb_build_object(
      'kind', c.kind, 'key', c.key, 'value', null, 'rev', c.rev)),
    '[]'::jsonb)
  into answer
  from cleared c;
  return answer;
end;
$$;

-- Older app versions write user_state as a whole. Each basket item and scan
-- that this write changed is merged into sync_entries, as a change made
-- without knowing the latest value. An item that is the same as before the
-- write is left alone: an old tab sends its whole, perhaps stale, copy, and
-- that copy must not undo newer changes. An item that is missing is not
-- treated as deleted, because the older version may not have seen it.
create or replace function public.user_state_to_sync()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  item jsonb;
  old_basket jsonb := '[]'::jsonb;
  old_history jsonb := '[]'::jsonb;
begin
  if tg_op = 'UPDATE' then
    if jsonb_typeof(old.basket) = 'array' then
      old_basket := old.basket;
    end if;
    if jsonb_typeof(old.history) = 'array' then
      old_history := old.history;
    end if;
  end if;
  for item in
    select x.value from jsonb_array_elements(
      case when jsonb_typeof(new.basket) = 'array'
        then new.basket else '[]'::jsonb end) as x
    except
    select y.value from jsonb_array_elements(old_basket) as y
  loop
    if jsonb_typeof(item -> 'product' -> 'barcode') = 'string' then
      perform public.sync_merge(
        new.user_id, 'basket', item -> 'product' ->> 'barcode', item);
    end if;
  end loop;
  for item in
    select x.value from jsonb_array_elements(
      case when jsonb_typeof(new.history) = 'array'
        then new.history else '[]'::jsonb end) as x
    except
    select y.value from jsonb_array_elements(old_history) as y
  loop
    if jsonb_typeof(item -> 'product' -> 'barcode') = 'string' then
      perform public.sync_merge(
        new.user_id, 'scan', item -> 'product' ->> 'barcode', item);
    end if;
  end loop;
  if new.country is not null
      and (tg_op = 'INSERT' or new.country is distinct from old.country) then
    perform public.sync_merge(new.user_id, 'country', 'country',
      jsonb_build_object('code', new.country));
  end if;
  return null;
end;
$$;

drop trigger if exists user_state_to_sync on public.user_state;
create trigger user_state_to_sync
  after insert or update on public.user_state
  for each row execute function public.user_state_to_sync();

-- A cart that an older app version saves is copied to sync_entries, unless
-- it was deleted there: then it is not saved at all.
create or replace function public.saved_carts_to_sync()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(new.user_id::text, 0));
  if exists (
    select 1 from public.sync_entries e
    where e.user_id = new.user_id and e.kind = 'cart' and e.key = new.id
      and e.value is null
  ) then
    return null;
  end if;
  perform public.sync_merge(new.user_id, 'cart', new.id, jsonb_build_object(
    'id', new.id,
    'saved_at',
    to_char(new.saved_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US'),
    'shop_name', new.shop_name,
    'items', new.items));
  return new;
end;
$$;

drop trigger if exists saved_carts_to_sync on public.saved_carts;
create trigger saved_carts_to_sync
  before insert or update on public.saved_carts
  for each row execute function public.saved_carts_to_sync();

-- A cart that an older app version deletes is deleted in sync_entries too.
-- Every saved cart already has its row there (from the copy below or the
-- trigger above), so this only updates it. It must not insert: it also runs
-- while "Delete my account" removes the carts, when a new row would break the
-- reference to auth.users and stop the deletion.
create or replace function public.saved_carts_deleted()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(old.user_id::text, 0));
  update public.sync_entries e set value = null
  where e.user_id = old.user_id and e.kind = 'cart' and e.key = old.id;
  return null;
end;
$$;

drop trigger if exists saved_carts_deleted on public.saved_carts;
create trigger saved_carts_deleted
  after delete on public.saved_carts
  for each row execute function public.saved_carts_deleted();

revoke all on function
  public.sync_stamp(),
  public.sync_year(text),
  public.sync_quantity(jsonb),
  public.sync_cart_readable(jsonb),
  public.sync_add_grades(jsonb, jsonb),
  public.sync_resolve(text, jsonb, jsonb),
  public.sync_merge(uuid, text, text, jsonb),
  public.sync_archive(),
  public.sync_push(jsonb),
  public.sync_clear(),
  public.user_state_to_sync(),
  public.saved_carts_to_sync(),
  public.saved_carts_deleted()
from public, anon;
grant execute on function
  public.sync_stamp(),
  public.sync_year(text),
  public.sync_quantity(jsonb),
  public.sync_cart_readable(jsonb),
  public.sync_add_grades(jsonb, jsonb),
  public.sync_resolve(text, jsonb, jsonb),
  public.sync_merge(uuid, text, text, jsonb),
  public.sync_archive(),
  public.sync_push(jsonb),
  public.sync_clear(),
  public.user_state_to_sync(),
  public.saved_carts_to_sync(),
  public.saved_carts_deleted()
to authenticated;

-- One-time copy of what accounts hold today. A row that is already in
-- sync_entries is left as it is, deletion markers included, so running the
-- script again adds nothing and brings nothing back. Old app versions can't
-- write meanwhile: the triggers above lock user_state and saved_carts until
-- the commit, and their writes then go through the triggers.
set local ecobasket.sync_copy = 'on';

insert into public.sync_entries (user_id, kind, key, value)
select s.user_id, 'basket', i.item -> 'product' ->> 'barcode', i.item
from public.user_state s
cross join lateral jsonb_array_elements(
  case when jsonb_typeof(s.basket) = 'array'
    then s.basket else '[]'::jsonb end) as i(item)
where jsonb_typeof(i.item -> 'product' -> 'barcode') = 'string'
on conflict (user_id, kind, key) do nothing;

insert into public.sync_entries (user_id, kind, key, value)
select s.user_id, 'scan', i.item -> 'product' ->> 'barcode', i.item
from public.user_state s
cross join lateral jsonb_array_elements(
  case when jsonb_typeof(s.history) = 'array'
    then s.history else '[]'::jsonb end) as i(item)
where jsonb_typeof(i.item -> 'product' -> 'barcode') = 'string'
on conflict (user_id, kind, key) do nothing;

insert into public.sync_entries (user_id, kind, key, value)
select s.user_id, 'country', 'country',
  jsonb_build_object('code', s.country)
from public.user_state s
where s.country is not null
on conflict (user_id, kind, key) do nothing;

insert into public.sync_entries (user_id, kind, key, value)
select c.user_id, 'cart', c.id, jsonb_build_object(
  'id', c.id,
  'saved_at',
  to_char(c.saved_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US'),
  'shop_name', c.shop_name,
  'items', c.items)
from public.saved_carts c
on conflict (user_id, kind, key) do nothing;

set local ecobasket.sync_copy = 'off';

commit;
