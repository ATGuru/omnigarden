# Apply OmniGarden cloud-account schema

The Flutter app can turn sign-in back on without this file, but garden sync, custom varieties, task checkmarks, frost dates, and Delete Account need the SQL in:

`supabase/migrations/20261231120000_restore_cloud_accounts.sql`

## Run it

1. Open the Supabase project **omnigarden** (`lltbcsnhapqmeyuzgmwj`).
2. Open **SQL Editor**.
3. Paste the full contents of `20261231120000_restore_cloud_accounts.sql`.
4. Run it once. It is written so a second run does not recreate objects.

Or, from a machine logged into the Supabase CLI:

```bash
supabase db query --linked -f supabase/migrations/20261231120000_restore_cloud_accounts.sql
```

## Auth setting to check

In **Authentication → Providers → Email**:

- Email sign-up must be enabled.
- If **Confirm email** is on, a new account cannot sync until the person opens the confirmation link. For emulator checks, turn confirmation off, or confirm the test inbox.

## What already existed

These tables were already in the project: `profiles`, `gardens`, `garden_plants`, `journal_entries`, `plants`, `zip_codes`, and the public `journal-photos` storage bucket. This migration keeps that data and adds the missing pieces listed above.
