# Module 4 Version 2 — Fixed usernames, company registration and admin reset

Incremental patch for the verified Module 3 project, no new dependencies. No local Node, CLI, VS Code or Git commands. The user performs dashboard configuration, SQL and upload. Assistant has not run SQL, builds, tests or deployments.

## 1. Configure Auth (Supabase dev project only)
Open Authentication → configuration/settings (sign-in providers if shown). Retain email/password sign-in; turn OFF Allow new users to sign up, anonymous sign-ins, and manual linking if enabled. Keep other providers disabled unless already required (this dedicated project only uses email/password). Leave normal email confirmation enabled; organizer will create/confirm accounts individually. Use minimum password length at least 12 if available, and unique randomly generated 16+ character passwords. Keep attack protection enabled. In Authentication → URL Configuration, set Site URL to https://tech-tycoon-teal.vercel.app (or your actual current deployment domain). No wildcard redirect URLs or extra provider setup needed. Organizer controls accounts through dashboard; do not add recovery or signup endpoints to the public app.

## 2. Create the 16 confirmed Auth users from the separate PRIVATE credential sheet
The separate CSV contains username, internal Auth email and unique strong temporary rehearsal password for team01–team15 and admin. NEVER upload it to GitHub or include it in the project source. Keep it private; provide each team only its own username/password and keep admin credentials restricted. Use fresh credentials on event day.

In Authentication → Users → Add user → Create new user (not Send invitation), enter the internal email + password from the sheet and Auto Confirm User. Players NEVER see or enter the internal email. Their login uses exact usernames team01–team15 and admin, mapped by src/auth/model.ts to the internal Auth email domain. The .example domain is reserved for example identifiers and not deliverable; if dashboard rejects it, stop and tell the assistant rather than improvising. Use an organizer-controlled domain with matching usernames if necessary; update AUTH_DOMAIN and all provisioning email addresses consistently. Do not disable confirmation globally or enable signup. Dashboard recovery is necessary for non-deliverable accounts. No signup, email/password creation or recovery workflow for participants.

## 2A. Apply revised migration
Before provisioning (and before any company name registration), open SQL Editor → New query, postgres role, run the entire `supabase/migrations/004_accounts_and_reset.sql` once. Expected success; marker updates to Schema 4. This migration adds nullable names, per-session name uniqueness, reset lineage and two guarded authenticated RPCs. No actual game is created yet. It assumes Module 3 is verified and original Module 4 has NOT been applied/provisioned. If you've already applied the old module, stop and report what was executed. Do not run the original Module 4 ZIP.

## 3. Provision the database
Once all 16 confirmed Auth users exist, open SQL Editor → New query as postgres. Copy the full template `supabase/setup/004_provision_competition.sql`.
Use exact email identifiers as supplied in the credential sheet. If a different controlled domain is required, update the email variables inside SQL Editor **and** AUTH_DOMAIN in frontend source before uploading; do not upload real personal emails or passwords. Confirm team order matches slot 01–15 and admin is correct. Run entire query once. Expected: "Provisioned 15 teams and 1 admin; competition is waiting". Do not rerun blindly or delete existing accounts/companies. The script refuses to provision a second live session and rolls back if an email is missing or unconfirmed.
It creates a development rehearsal session, 15 unnamed companies, 16 memberships, 5 inventory rows per company (locked products have zero inventory), 3 workforce rows, 3 workstations, 2 inactive production lines and one opening-capital ledger entry per company. No manufacturing/sales or timer runs. Players will start production in Module 6. No game starts in Module 4.

## 4. Verify provisioning and isolation
Run each entire file in a separate Supabase SQL Editor query as postgres:
- `supabase/checks/004_verify_provisioning.sql`: all ten PASS.
- `supabase/checks/004_verify_role_isolation.sql`: PASS message, checks Team 01, Team 02, admin, blocked direct writes and role elevation, results hidden before publishing. Uses transaction-scoped actual membership IDs and simulated authenticated request claims. Temporary result fixtures and publication are rolled back. Run only on waiting dev session with no results. If error, stop and send exact error. No real publication occurs.
- `supabase/checks/004_verify_registration_reset.sql`: PASS message. Run before real company names are registered; checks one-time registration, duplicate names, rejected early/team resets, actual reset RPC with published fixtures, identical reset retry, fresh resources, preserved previous results and reused accounts. All fixtures and reset are rolled back.
- Rerun provisioning verification after both rollback tests; all ten PASS, companies remain unnamed and no results exist.
Module 3 verification assumed Schema 3 and no accounts. Do not rerun the old full verification as a current-schema acceptance test; all original table RLS policies remain unchanged. The two narrow authenticated RPCs are now allowed.

## 5. GitHub upload
Extract incremental ZIP. Upload all supplied files preserving paths, replacing App.tsx and the updated root tracking docs. Keep package.json, package-lock.json, CI (including npm 11 fix), styles.css, src/services/supabase.ts, game config, all earlier SQL and env settings unchanged. Upload the **unmodified email template**, not your filled-in query. No password or secret files. Commit message: Module 4 - Authentication and team accounts.
Check GitHub Actions passes all tests, then Vercel latest deployment is Ready.

## 6. Real browser verification
Use separate browsers/profiles (regular and incognito can separate two sessions; separate browser for a third). Incognito windows of the same browser often share storage. Do not test multiple accounts in tabs sharing one storage profile.
- Signed out: open deployed site, login appears. Visit /#/admin and /#/team signed out, login remains.
- Login team01 with issued username/password. URL #/team, registration form only for unnamed company. Enter a unique test company name, submit; cash ₹10,00,000, level 1, workforce 10. Refresh retains name. Click Verify account access: expected 7/7 PASS from actual JWT (broad unfiltered-by-company reads return only own rows).
- Open #/admin as Team 01: redirected to #/team, no admin data. Refresh: same identity and company. Sign out: login appears and protected hash cannot display data.
- In separate browser context, login team02: choose a distinct test company name, only own named company; 7/7 PASS. Test Team 02/#/admin same way.
- Admin login: #/admin and all 15 companies; 7/7 PASS. #/team returns admin route. Refresh/sign out test. Admin roster shows unnamed or registered companies. Reset control only appears after results_published; game ending and publishing are not available yet. SQL rollback test validates reset now; real end-to-end reset will be tested after Modules 12/13.
- Test incorrect password: generic sign-in error; no protected data. Verify disabled signup and anonymous login in Auth settings. Optionally sign in every remaining team before rehearsal to confirm issued credentials.
- Send screenshots of ten SQL checks, SQL isolation PASS, login/team/admin pages and their access checks, plus GitHub Actions. Hide emails/passwords and tokens. Do not send secret keys. 
- Real unassigned/no-membership user screen is handled, though testing an extra user is optional; do not create unnecessary accounts if the participant count must remain 16.

## Security and limitations
Authorization is derived exclusively from the membership row read under a valid signed-in JWT, not from editable Auth metadata, URL, browser-stored role or email naming convention. Browser hash guards are for navigation, not security; all company data is protected by database RLS. Supabase Auth persists session locally and refreshes tokens; sign out uses local scope and clears the current browser session. A still-valid stolen access token remains valid until expiry, so never share tokens or use shared browser profiles. If an account is compromised, use dashboard account controls and revoke its membership; database checks use current membership. Game state is not stored in the browser. New mutations are restricted to one-time own-name registration while waiting and admin-only reset after all results are published. Actual end and publish controls are pending; no production, market events or Cron jobs introduced. Reset archives the entire old session, creates a new waiting session and fresh company IDs, reuses memberships/slot accounts, and keeps prior results intact. Retry of the same source returns the existing child; an older session cannot create a competing active session. Clients check latest authorized session every 12 seconds and on focus, or use Refresh access; full Realtime comes later. Initial schema version now 4. Future admin start must reject any unnamed company; scoring must use non-null registered names. The game may not start from a reset until all 15 names are registered.

Official docs:
- https://supabase.com/docs/guides/auth/general-configuration
- https://supabase.com/docs/guides/auth/passwords
- https://supabase.com/docs/reference/javascript/auth-signinwithpassword
- https://supabase.com/docs/reference/javascript/auth-onauthstatechange
