-- Fix Delete Account after the private photo migration.
-- Supabase rejects a direct DELETE on storage.objects:
-- "Direct deletion from storage tables is not allowed. Use the Storage API instead."
-- The app removes the signed-in user's journal photos through the Storage API
-- before it calls delete_user_account. This function deletes the account rows
-- and the login, and it no longer touches storage.objects.
--
-- Run this on project lltbcsnhapqmeyuzgmwj if
-- 20261231180000_private_journal_photos.sql was already applied with the
-- direct storage delete. Safe to run more than once.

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
