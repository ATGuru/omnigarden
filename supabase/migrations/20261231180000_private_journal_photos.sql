-- Make OmniGarden journal photos private.
-- Run this in the Supabase SQL editor for project lltbcsnhapqmeyuzgmwj
-- (omnigarden), after 20261231120000_restore_cloud_accounts.sql.
-- Safe to run more than once.
--
-- What this does:
-- 1. Makes the journal-photos bucket private, so a public URL no longer
--    opens a photo.
-- 2. Lets a signed-in user read, upload, replace, and delete only the
--    files under their own folder, named with their user id.
-- 3. Makes Delete Account remove that user's photo files too.
--
-- Existing files already live under <user id>/..., so their stored paths
-- keep working. The app opens them with a signed URL.

update storage.buckets
set public = false
where id = 'journal-photos';

drop policy if exists "Public can view photos" on storage.objects;
drop policy if exists "Users can read their own photos" on storage.objects;
drop policy if exists "Users can upload their own photos" on storage.objects;
drop policy if exists "Users can update their own photos" on storage.objects;
drop policy if exists "Users can delete their own photos" on storage.objects;

create policy "Users can read their own photos"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'journal-photos'
    and (select auth.uid())::text = (storage.foldername(name))[1]
  );

create policy "Users can upload their own photos"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'journal-photos'
    and (select auth.uid())::text = (storage.foldername(name))[1]
  );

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

create policy "Users can delete their own photos"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'journal-photos'
    and (select auth.uid())::text = (storage.foldername(name))[1]
  );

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

  delete from storage.objects
    where bucket_id = 'journal-photos'
      and (storage.foldername(name))[1] = delete_user_account.user_id::text;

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
