# Module 12 — Administrator competition controls

Install over Module 11 (schema 9), with the rehearsal already archived. This is a **delta ZIP**, not a full repository.

## Changes
- Admin can save a duration of **15–120 minutes in five-minute increments** before start. Default 90 minutes. Fixed 30-second ticks and 5-minute simulated months remain unchanged: 60 min = 120 ticks / 12 months, 120 min = 240 ticks / 24 months. No midgame duration edits, no accelerated economic clock.
- 15 default teams, optional Team 16 and Team 17, sequentially added by the administrator before start. The server creates each company's identical ₹10 lakh opening balance, inventory, employee/workstation rows, production lines and opening ledger once. Extra teams must register just like the original teams. No public signup and no service key in frontend.
- Official competition and rehearsal modes share guarded Start, Pause, Resume and End Early. Start requires all assigned companies named and existing active scheduler. End Early requires paused status, at least one processed tick, no open market situation, explicit confirmation; preserves real processed ticks/state and does not simulate remaining time or publish any results. Module 13 must value outstanding work in progress / pending capital and liabilities on early termination.
- Official market launches enabled, 60-second shared deadline unchanged; submission denominator reflects assigned teams. Near-real-time sync, advisor offers, production cutoffs, remaining time and loan cutoff reflect configured duration.
- Start, settings, add team, pause/resume and early finish retain request UUID retry/audit. Admin-only security checks on all mutation paths. No RLS relaxation. No changes to existing product prices, salary, NPC graphics, etc.
- Anonymous city buildings are scenery, not representations of actual opponents. Their count need not change.
- Extra slots cannot be removed after addition within the same session; do not add unless needed. Official reset after published results retains the assigned roster, defaults next duration to 90 minutes. Development archive restores 15 unnamed teams and 90 minutes without deleting archived history or Auth users.

## 1. Check prerequisites (Supabase SQL Editor)

    select public.tt_schema_version();
    select id,status,is_rehearsal,processed_tick from public.tt_sessions
      order by created_at desc,id desc limit 1;
    select jobname,active from cron.job where jobname='tech-tycoon-engine-30s';

Expected schema 9, waiting, false, tick 0, Cron false. Do not migrate mid-rehearsal. Existing 15 accounts remain untouched.

## 2. Provision two reserve logins once

In Supabase Authentication > Users, create users with the following internal email addresses and private, unique organizer-chosen passwords. Mark their emails confirmed (these are internal identifiers, not real mailboxes). Do not send invitation emails. If an account already exists, verify it is confirmed instead of creating a duplicate.

| Participant username | Internal Auth identifier |
|---|---|
| team16 | team16@techtycoon.example |
| team17 | team17@techtycoon.example |

Keep passwords privately. Do not commit passwords to GitHub. These accounts do not occupy slots until the admin adds them. They are required for the full rollback test. A reserve account alone has no new live-session membership or access.

## 3. Database migration and verification

Execute entire `supabase/migrations/010_admin_controls.sql` as one SQL Editor query.
Then verify `select public.tt_schema_version();` → 10.
Execute entire `supabase/checks/010_verify_admin_controls.sql` separately. Expected final PASS message including 17-team initialization/isolation, short/extended finish, role gates, registration, official controls, market and early finish; rolled back. The check temporarily enables Cron inside its uncommitted transaction, rolls it back, and uses synthetic late tick fixtures, not a full 120-minute endurance test. If error, stop and report full message; don't manually force constraints or rerun successful migration.

Confirm default waiting session, 5400 duration, 15 unnamed companies, Cron inactive after test.

## 4. GitHub/Vercel deployment

Extract ZIP. Upload files under **src/** to their exact corresponding repository paths (including new engine files). Replace matching files. Keep all other prior files, artwork, packages, CI, lockfiles, config and SQL history. Upload migration, checks, setup and documentation to matching paths if desired. If you had manually customized Mira's name in AdvisorPanel.tsx, retain that customization when applying the one changed duration expression. 
Wait for GitHub Actions success and Vercel Ready status. Hard-refresh every open team/admin tab (Ctrl+Shift+R). Admin header must say Module 12 — Competition Controls. No new dependencies, scheduled jobs, backend service or hosting plan.

## 5. Browser rehearsal (do not use official start with real participants yet)

1. Leave Cron OFF. Open admin waiting screen. Save 60 minutes; expect 60:00, 12 months and 120 ticks. Open already registered team after preparing names in step 3 to observe clock. Test 120 minutes displays 120:00, 24 months and 240 ticks. Set desired rehearsal duration (e.g. 15 or 20 minutes).
2. Click Add Team 16, confirm; then Add Team 17, confirm. Roster 17, both have same starting values. Verify both reserve accounts can sign in and register only own name; log out or separate browser profiles. With at least one company unnamed, start remains disabled.
3. Run entire `supabase/setup/010_prepare_rehearsal.sql` with Cron OFF; this marks latest waiting session as development rehearsal and fills only unnamed company names, including the optional teams. Refresh access. Expect 17/17 registered and rehearsal clearly labeled. 
4. Enable existing scheduler in Supabase:

       select cron.alter_job(job_id := (select jobid from cron.job where jobname='tech-tycoon-engine-30s'), active := true);

5. Confirm checkbox, Start rehearsal. Open at least two team windows (one extra team). Compare clock/tick totals. Verify duration and extra teams are locked.
6. Activate production, pause and verify all team/admin clocks freeze; resume; trigger market situation and verify all tested teams get identical deadline and admin shows 17-team denominator. Wait for resolution. Verify no team actions manually allowed during market. Pause during the event if testing resumed deadline. Do not end while market open.
7. Once at least one tick processed and no open event, pause, check early-end confirmation and end; both clients should show finished, time 00:00, and actual processed ticks less than max. Or let natural finish occur. No scores yet. Real official reset remains locked until Module 13 publishes results.
8. Turn Cron OFF:

       select cron.alter_job(job_id := (select jobid from cron.job where jobname='tech-tycoon-engine-30s'), active := false);

9. Run entire `supabase/setup/010_archive_rehearsal.sql`. It restores normal 15 unnamed teams, 90 minutes and 0 ticks, keeps extra Auth accounts and old rehearsal data archived. Do not use 009 scripts after schema 10.

## Screenshots to submit
- Schema 10 and SQL PASS; GitHub Actions success.
- Waiting admin showing duration 60 and 120 (time, total months/ticks).
- Roster 17/17, Team 16/17 row and signed-in extra team view.
- Running admin/team screens, disabled setup controls.
- Pause and resume; shared market announcement with 17 denominator and settlement.
- Finished early or natural end (no scoring yet).
- Archive result and Cron inactive.

## Known verification scope
Prepared by static source review, not executed in local server/browser or against your Supabase/Vercel. User-run SQL rollback and GitHub Actions required; final 17-client concurrent load and full duration test remain Module 15. Official start is now possible, but do NOT run a real competition before evaluation/scoring and deployment testing. Scheduler remains managed through organizer Supabase as before. 
