# Apply OmniGarden cloud-account schema

The Flutter app can turn sign-in back on without these files, but garden sync and private photos need both SQL files below.

## 1. Cloud accounts and garden sync

`supabase/migrations/20261231120000_restore_cloud_accounts.sql`

This was already applied to the live **omnigarden** project (`lltbcsnhapqmeyuzgmwj`). Run it only if that project does not yet have the sync tables and row-level security.

## 2. Private journal photos

`supabase/migrations/20261231180000_private_journal_photos.sql`

Run this after the first file. It:

- makes the `journal-photos` bucket private
- lets each signed-in user read, upload, replace, and delete only files under `<user id>/...`
- leaves photo deletion to the app, which removes the signed-in user's files through the Storage API before Delete Account runs

Existing photos already use that folder layout, so their stored paths keep working. The app opens them with a signed URL.

## Run them

1. Open the Supabase project **omnigarden** (`lltbcsnhapqmeyuzgmwj`).
2. Open **SQL Editor**.
3. If the first migration is not already applied, paste the full contents of `20261231120000_restore_cloud_accounts.sql` and run it once.
4. Paste the full contents of `20261231180000_private_journal_photos.sql` and run it once. It is written so a second run does not recreate objects.
5. If an earlier copy of that photo migration was already applied, also run `20261231190000_delete_account_keeps_storage_api.sql`. That restores Delete Account after Supabase rejected a direct delete of photo rows.

Or, from a machine logged into the Supabase CLI:

```bash
supabase db query --linked -f supabase/migrations/20261231120000_restore_cloud_accounts.sql
supabase db query --linked -f supabase/migrations/20261231180000_private_journal_photos.sql
supabase db query --linked -f supabase/migrations/20261231190000_delete_account_keeps_storage_api.sql
```

## Auth setting to check

In **Authentication → Providers → Email**:

- Email sign-up must be enabled.
- If **Confirm email** is on, a new account cannot sync until the person opens the confirmation link. For emulator checks, turn confirmation off, or confirm the test inbox.

## What already existed

These tables were already in the project: `profiles`, `gardens`, `garden_plants`, `journal_entries`, `plants`, `zip_codes`, and the `journal-photos` storage bucket. The first migration keeps that data and adds the missing sync pieces. The second migration makes that photo bucket private.
