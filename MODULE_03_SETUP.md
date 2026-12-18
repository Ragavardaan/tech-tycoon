# Module 3 — Database architecture and security

This is an incremental patch for the verified Module 2 GitHub repository. Do not replace the repository, package-lock.json, CI workflow, environment variables or dependency versions. No local Node.js, VS Code or terminal is needed. No SQL, builds or app tests have been executed by the assistant.

## 1. Apply the migration in Supabase

1. Open the **tech-tycoon-dev** project (not the About Us project).
2. Open SQL Editor → New query. Confirm the role selector is postgres.
3. Open the extracted file `supabase/migrations/003_database_foundation.sql` in a normal browser text viewer or Notepad. Copy its entire contents, including BEGIN and COMMIT, into SQL Editor.
4. Click Run **once**. Expected: Success / no rows returned. Do not split the migration. It intentionally fails if run a second time; if the outcome is unclear, check Table Editor and run the verification file rather than repeating blindly. On an error, send the exact error before proceeding.
5. Confirm Table Editor shows the new public tt_ tables. Do not change grants or RLS in Table Editor. In API settings, keep `tt_private` out of the exposed schemas. Public is the application API schema; Data API must stay enabled.

The SQL uses explicit grants/RLS, independent of automatic grant settings. No public table write access is provided, including to signed-in admin accounts. Privileged actions will be implemented only in reviewed RPC functions in future modules. Supabase dashboard postgres is a trusted operator; do not give its credentials to participants.

## 2. Verify in Supabase (before GitHub upload)

Run each of these in its **own** new SQL Editor query as postgres, copying the whole file:

- `supabase/checks/003_verify_foundation.sql` — expect 15 rows with PASS, including 21 public tables and 7 private tables, RLS, grants, product seed values, level seed values and pricing. No account or competition is expected yet.
- `supabase/checks/003_verify_browser_roles.sql` — expect a final PASS message. Uses database roles and an empty JWT context; wraps its probes in a rolled-back transaction. The intentionally denied update probes do not change data.

If either reports FAIL/error, stop and share the error/result screenshot. Do not disable RLS, grant all, expose the private schema or delete tables to fix a verification failure.

These checks do not prove cross-team isolation using real accounts; that test is blocked until Module 4 creates accounts. They do verify the intended grants, policy presence, seed data and signed-out/unmapped behavior.

## 3. Upload incremental files to GitHub

Extract the ZIP. Upload its contents to the existing repository root, preserving folders:
- `supabase/migrations/003_database_foundation.sql`
- `supabase/checks/003_verify_foundation.sql`
- `supabase/checks/003_verify_browser_roles.sql`
- `src/App.tsx` — the only replaced application source file
- Root Markdown files: `MODULE_03_SETUP.md`, `GAME_SPECIFICATION.md`, `ARCHITECTURE.md`, `PROJECT_STATUS.md`, `CHANGELOG.md`, `TESTING_STATUS.md`

The root must continue to contain the existing package.json, package-lock.json, .github/workflows/ci.yml, and all original files. Do not upload the ZIP itself to GitHub. If creating nested directories via GitHub's web UI, use Add file → Create new file and type the full relative path, then paste the contents. Commit all changes. Commit message: Module 3 - Database foundation and security.

## 4. Verify the cloud build and database connection

1. GitHub → Actions → latest Tech Tycoon Checks: ensure every step passes.
2. Vercel → deployment for the latest GitHub commit: wait for Ready.
3. Open the deployed website and refresh. The top-right label should be Development build · Module 3.
4. The setup screen should show **Supabase database connectivity: Connected · Schema 3**. This means the browser contacted the database via the read-only health RPC and received the migration version. If it says Not verified, confirm the migration passed and the Vercel environment variables point to this same project; send a screenshot rather than sharing credentials.
5. Send the 15-row SQL verification result, browser-role test result, GitHub Actions success and site screenshot.

No dependency changes, Vercel config changes, Auth account creation, Realtime publication or Cron jobs are needed in Module 3. Do not enable public signup or create demo accounts yet. Module 4 provisions the game session, companies and accounts. Module 5 adds authoritative scheduled simulation and state-changing RPCs.

## Security boundary

Public API tables contain only safe common announcements or RLS-filtered rows. Results are administrator-only until explicit publication. The internal tt_private schema stores hidden future opportunities, effects, retry receipts, tick identities and audit data. It is never added to exposed schemas or Realtime publications. The only anonymous game RPC returns the schema version. Publishable key is fine in the browser; secret/database password never is.

## References

- Supabase Row Level Security: https://supabase.com/docs/guides/database/postgres/row-level-security
- Securing the API: https://supabase.com/docs/guides/api/securing-your-api
- API keys: https://supabase.com/docs/guides/getting-started/api-keys
- Server-side scheduling planned for Module 5: https://supabase.com/docs/guides/cron/quickstart
