-- Restore OmniGarden cloud accounts and garden sync.
-- Run this in the Supabase SQL editor for project lltbcsnhapqmeyuzgmwj
-- (omnigarden), or apply it with the Supabase CLI. Safe to run more than once.
--
-- What this does:
-- 1. Lets garden plants and journal entries store catalog IDs, local catalog
--    IDs, and custom variety IDs (those are not always UUIDs).
-- 2. Adds the plant status values the app already uses.
-- 3. Adds tables for custom varieties and weekly task checkmarks.
-- 4. Stores frost-date overrides on the profile.
-- 5. Tightens row-level security so each signed-in user can only read and
--    write their own rows.
-- 6. Fixes Delete Account so it checks the signed-in user, deletes that
--    user's rows, and removes the login.

-- ── Plant IDs are text so local catalog and custom varieties can sync ──
alter table public.garden_plants
  drop constraint if exists garden_plants_plant_id_fkey;
alter table public.journal_entries
  drop constraint if exists journal_entries_plant_id_fkey;

alter table public.garden_plants
  alter column plant_id type text using plant_id::text;
alter table public.journal_entries
  alter column plant_id type text using plant_id::text;

-- ── Status values used by the plant screen ──
alter type public.garden_plant_status add value if not exists 'started';
alter type public.garden_plant_status add value if not exists 'flowering';
alter type public.garden_plant_status add value if not exists 'harvesting';
alter type public.garden_plant_status add value if not exists 'done';

-- ── Profile frost overrides and area already live on profiles ──
alter table public.profiles
  add column if not exists frost_override_zone text,
  add column if not exists frost_override_last text,
  add column if not exists frost_override_first text;

-- ── Custom varieties ──
create table if not exists public.custom_varieties (
  id text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  based_on_plant_id text,
  latin_name text not null default '',
  emoji text not null default '🌱',
  category text not null default '',
  sun_requirement text not null default 'Full Sun',
  water_needs text not null default 'Medium',
  mature_height text not null default 'Varies',
  days_to_maturity integer not null default 60,
  notes text,
  calendar_by_zone jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

create index if not exists custom_varieties_user_id_idx
  on public.custom_varieties (user_id);

-- ── Weekly task checkmarks ──
create table if not exists public.garden_task_completions (
  user_id uuid not null references auth.users (id) on delete cascade,
  task_id text not null,
  done boolean not null default true,
  updated_at timestamptz not null default now(),
  primary key (user_id, task_id)
);

-- ── Grants: signed-in users can reach their tables; anon cannot write gardens ──
grant select, insert, update, delete on public.custom_varieties to authenticated;
grant select, insert, update, delete on public.garden_task_completions to authenticated;
grant select, insert, update, delete on public.gardens to authenticated;
grant select, insert, update, delete on public.garden_plants to authenticated;
grant select, insert, update, delete on public.journal_entries to authenticated;
grant select, insert, update, delete on public.profiles to authenticated;

revoke all on public.custom_varieties from anon;
revoke all on public.garden_task_completions from anon;

alter table public.custom_varieties enable row level security;
alter table public.garden_task_completions enable row level security;

-- ── Replace broad ALL policies with per-command policies and WITH CHECK ──
drop policy if exists "Users can manage their own gardens" on public.gardens;
drop policy if exists "Users can read own gardens" on public.gardens;
drop policy if exists "Users can insert own gardens" on public.gardens;
drop policy if exists "Users can update own gardens" on public.gardens;
drop policy if exists "Users can delete own gardens" on public.gardens;

create policy "Users can read own gardens"
  on public.gardens for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "Users can insert own gardens"
  on public.gardens for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "Users can update own gardens"
  on public.gardens for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "Users can delete own gardens"
  on public.gardens for delete to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can manage their own garden plants" on public.garden_plants;
drop policy if exists "Users can read own garden plants" on public.garden_plants;
drop policy if exists "Users can insert own garden plants" on public.garden_plants;
drop policy if exists "Users can update own garden plants" on public.garden_plants;
drop policy if exists "Users can delete own garden plants" on public.garden_plants;

create policy "Users can read own garden plants"
  on public.garden_plants for select to authenticated
  using (
    garden_id in (
      select gardens.id from public.gardens
      where gardens.user_id = (select auth.uid())
    )
  );
create policy "Users can insert own garden plants"
  on public.garden_plants for insert to authenticated
  with check (
    garden_id in (
      select gardens.id from public.gardens
      where gardens.user_id = (select auth.uid())
    )
  );
create policy "Users can update own garden plants"
  on public.garden_plants for update to authenticated
  using (
    garden_id in (
      select gardens.id from public.gardens
      where gardens.user_id = (select auth.uid())
    )
  )
  with check (
    garden_id in (
      select gardens.id from public.gardens
      where gardens.user_id = (select auth.uid())
    )
  );
create policy "Users can delete own garden plants"
  on public.garden_plants for delete to authenticated
  using (
    garden_id in (
      select gardens.id from public.gardens
      where gardens.user_id = (select auth.uid())
    )
  );

drop policy if exists "Users can manage their own journal entries" on public.journal_entries;
drop policy if exists "Users can read own journal entries" on public.journal_entries;
drop policy if exists "Users can insert own journal entries" on public.journal_entries;
drop policy if exists "Users can update own journal entries" on public.journal_entries;
drop policy if exists "Users can delete own journal entries" on public.journal_entries;

create policy "Users can read own journal entries"
  on public.journal_entries for select to authenticated
  using (
    garden_id in (
      select gardens.id from public.gardens
      where gardens.user_id = (select auth.uid())
    )
  );
create policy "Users can insert own journal entries"
  on public.journal_entries for insert to authenticated
  with check (
    garden_id in (
      select gardens.id from public.gardens
      where gardens.user_id = (select auth.uid())
    )
  );
create policy "Users can update own journal entries"
  on public.journal_entries for update to authenticated
  using (
    garden_id in (
      select gardens.id from public.gardens
      where gardens.user_id = (select auth.uid())
    )
  )
  with check (
    garden_id in (
      select gardens.id from public.gardens
      where gardens.user_id = (select auth.uid())
    )
  );
create policy "Users can delete own journal entries"
  on public.journal_entries for delete to authenticated
  using (
    garden_id in (
      select gardens.id from public.gardens
      where gardens.user_id = (select auth.uid())
    )
  );

drop policy if exists "Users can read own profile" on public.profiles;
drop policy if exists "Users can upsert own profile" on public.profiles;
drop policy if exists "Users can insert own profile" on public.profiles;
drop policy if exists "Users can update own profile" on public.profiles;

create policy "Users can read own profile"
  on public.profiles for select to authenticated
  using ((select auth.uid()) = id);
create policy "Users can insert own profile"
  on public.profiles for insert to authenticated
  with check ((select auth.uid()) = id);
create policy "Users can update own profile"
  on public.profiles for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

drop policy if exists "Users can manage own custom varieties" on public.custom_varieties;
create policy "Users can manage own custom varieties"
  on public.custom_varieties for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can manage own task completions" on public.garden_task_completions;
create policy "Users can manage own task completions"
  on public.garden_task_completions for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- ── Storage: signed-in users can replace files in their own folder ──
drop policy if exists "Users can update their own photos" on storage.objects;
create policy "Users can update their own photos"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'journal-photos'
    and (select auth.uid())::text = (storage.foldername(name))[1]
  )
  with check (
    bucket_id = 'journal-photos'
    and (select auth.uid())::text = (storage.foldername(name))[1]
  );

-- ── Delete account: only the signed-in user, and actually remove the login ──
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
