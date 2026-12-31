-- OmniGarden Pro garden data: beds, seed inventory, and past seasons.
-- Run this in the Supabase SQL editor for project lltbcsnhapqmeyuzgmwj
-- (omnigarden), or apply it with the Supabase CLI. Safe to run more than once.
--
-- Each signed-in user can only read and write their own rows.
-- Pricing is not part of this change. The app gates these features with a
-- local flag.

create table if not exists public.garden_beds (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  garden_id uuid not null references public.gardens (id) on delete cascade,
  name text not null default 'Bed',
  width_ft numeric,
  length_ft numeric,
  layout_mode text not null default 'grid',
  row_count integer not null default 1,
  placements jsonb not null default '[]'::jsonb,
  updated_at timestamptz not null default now()
);

create index if not exists garden_beds_user_id_idx
  on public.garden_beds (user_id);
create index if not exists garden_beds_garden_id_idx
  on public.garden_beds (garden_id);

create table if not exists public.seed_inventory (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  variety_name text not null,
  plant_id text,
  quantity integer not null default 0,
  source text,
  packed_year integer,
  packed_date text,
  notes text,
  updated_at timestamptz not null default now()
);

create index if not exists seed_inventory_user_id_idx
  on public.seed_inventory (user_id);

create table if not exists public.past_seasons (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  year integer,
  archived_at timestamptz not null default now(),
  snapshot jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

create index if not exists past_seasons_user_id_idx
  on public.past_seasons (user_id);

grant select, insert, update, delete on public.garden_beds to authenticated;
grant select, insert, update, delete on public.seed_inventory to authenticated;
grant select, insert, update, delete on public.past_seasons to authenticated;

revoke all on public.garden_beds from anon;
revoke all on public.seed_inventory from anon;
revoke all on public.past_seasons from anon;

alter table public.garden_beds enable row level security;
alter table public.seed_inventory enable row level security;
alter table public.past_seasons enable row level security;

drop policy if exists "Users can read own garden beds" on public.garden_beds;
drop policy if exists "Users can insert own garden beds" on public.garden_beds;
drop policy if exists "Users can update own garden beds" on public.garden_beds;
drop policy if exists "Users can delete own garden beds" on public.garden_beds;

create policy "Users can read own garden beds"
  on public.garden_beds for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "Users can insert own garden beds"
  on public.garden_beds for insert to authenticated
  with check (
    (select auth.uid()) = user_id
    and garden_id in (
      select gardens.id from public.gardens
      where gardens.user_id = (select auth.uid())
    )
  );
create policy "Users can update own garden beds"
  on public.garden_beds for update to authenticated
  using ((select auth.uid()) = user_id)
  with check (
    (select auth.uid()) = user_id
    and garden_id in (
      select gardens.id from public.gardens
      where gardens.user_id = (select auth.uid())
    )
  );
create policy "Users can delete own garden beds"
  on public.garden_beds for delete to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can read own seed inventory" on public.seed_inventory;
drop policy if exists "Users can insert own seed inventory" on public.seed_inventory;
drop policy if exists "Users can update own seed inventory" on public.seed_inventory;
drop policy if exists "Users can delete own seed inventory" on public.seed_inventory;

create policy "Users can read own seed inventory"
  on public.seed_inventory for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "Users can insert own seed inventory"
  on public.seed_inventory for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "Users can update own seed inventory"
  on public.seed_inventory for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "Users can delete own seed inventory"
  on public.seed_inventory for delete to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can read own past seasons" on public.past_seasons;
drop policy if exists "Users can insert own past seasons" on public.past_seasons;
drop policy if exists "Users can update own past seasons" on public.past_seasons;
drop policy if exists "Users can delete own past seasons" on public.past_seasons;

create policy "Users can read own past seasons"
  on public.past_seasons for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "Users can insert own past seasons"
  on public.past_seasons for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "Users can update own past seasons"
  on public.past_seasons for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "Users can delete own past seasons"
  on public.past_seasons for delete to authenticated
  using ((select auth.uid()) = user_id);

create or replace function public.delete_user_account(user_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null or auth.uid() <> delete_user_account.user_id then
    raise exception 'You can only delete your own account.';
  end if;

  delete from public.journal_entries
    where garden_id in (
      select id from public.gardens where gardens.user_id = delete_user_account.user_id
    );
  delete from public.garden_plants
    where garden_id in (
      select id from public.gardens where gardens.user_id = delete_user_account.user_id
    );
  delete from public.garden_beds
    where garden_beds.user_id = delete_user_account.user_id;
  delete from public.seed_inventory
    where seed_inventory.user_id = delete_user_account.user_id;
  delete from public.past_seasons
    where past_seasons.user_id = delete_user_account.user_id;
  delete from public.reminders where reminders.user_id = delete_user_account.user_id;
  delete from public.garden_task_completions
    where garden_task_completions.user_id = delete_user_account.user_id;
  delete from public.custom_varieties
    where custom_varieties.user_id = delete_user_account.user_id;
  delete from public.gardens where gardens.user_id = delete_user_account.user_id;
  delete from public.user_preferences
    where user_preferences.user_id = delete_user_account.user_id;
  delete from public.profiles where profiles.id = delete_user_account.user_id;
  delete from auth.users where auth.users.id = delete_user_account.user_id;
end;
$$;

revoke all on function public.delete_user_account(uuid) from public, anon;
grant execute on function public.delete_user_account(uuid) to authenticated;
