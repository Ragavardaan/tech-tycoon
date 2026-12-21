# Module 5 — Dashboard-only installation

## 0. Preconditions
- Dedicated Tech Tycoon Supabase project (not About Us).
- Module 4 deployed, schema 4, 15 fresh unnamed companies, no actual game started. Clear the two test names first. No need to delete users, recreate accounts or run Module 4 setup again.
- No changes to Vercel environment variables, CI workflow, dependencies or package-lock.json. Do not upload ZIP itself, credentials or private provisioning SQL to GitHub.

## 1. Supabase migration
Open Supabase SQL Editor > New query. Paste entire `supabase/migrations/005_simulation_engine.sql` including BEGIN/COMMIT. Run once as postgres. Expected success. Check with:
```sql
select public.tt_schema_version();
```
Expected 5. If any migration error, stop and share exact error; do not run individual fragments, disable RLS or skip errors. Migration is atomic.

## 2. Rollback verification
Before enabling the scheduler, paste entire `supabase/checks/005_verify_engine.sql` in a new query and Run. It temporarily assigns all 15 names, tests with real mapped role IDs, simulates 180 economic ticks and rolls everything back. It does not spend your live event's 90 minutes or consume team resources. May take longer than earlier checks. Expected final row starts PASS. If an error or timeout occurs, do not schedule or deploy until diagnosed; ensure no uncommitted transaction (ROLLBACK if required). The diagnostic test uses fixture rows, not a true network/endurance test.
Recheck current state:
```sql
select s.status,s.processed_tick,count(c.id) as companies,count(c.name) as names
from public.tt_sessions s join public.tt_companies c on c.session_id=s.id
where s.status='waiting' group by s.id,s.status,s.processed_tick;
```
Expected waiting / 0 / 15 / 0.

## 3. Enable scheduler
In Supabase dashboard, open Cron under Integrations (or database extensions, enable pg_cron if the dashboard prompts). Use the dashboard's own enable flow. Then run `supabase/setup/005_schedule_engine.sql` in SQL Editor as postgres. Expected positive job ID. Scheduler needs PostgreSQL version supporting sub-minute jobs.
Wait roughly 90 seconds; run `supabase/checks/005_verify_scheduler.sql`. Expect one active job named tech-tycoon-engine-30s, schedule 30 seconds, recent succeeded statuses, waiting state with zero processed ticks and elapsed seconds. Do not run a duplicate test job.
When not actively rehearsing, deactivate this job via Cron Jobs > Active toggle, or:
```sql
select cron.alter_job(job_id := (select jobid from cron.job where jobname='tech-tycoon-engine-30s'), active := false);
```
Re-enable with the same query and active := true before later tests/competition. Do not leave the job running for months while idle; job history grows. Do not start actual game in Module 5. Scheduler is independent of Vercel.
Official setup reference: https://supabase.com/docs/guides/cron/quickstart

## 4. GitHub upload (15 files)
Extract the ZIP. Upload or create files at the exact relative paths. Replace existing App.tsx and the five existing root record documents. Add the four engine files, new setup guide, and four SQL files. Preserve all prior modules; do not replace package.json, package-lock.json, .github/workflows/ci.yml, .env settings or existing src/auth files.
- Root: ARCHITECTURE.md, CHANGELOG.md, GAME_SPECIFICATION.md, PROJECT_STATUS.md, TESTING_STATUS.md, MODULE_05_SETUP.md.
- src/App.tsx.
- src/engine/EnginePanel.tsx, engine.css, model.ts, model.test.ts.
- supabase/migrations/005_simulation_engine.sql
- supabase/checks/005_verify_engine.sql, 005_verify_scheduler.sql
- supabase/setup/005_schedule_engine.sql
Total 15 files (six root, five src, four SQL). Upload a batch via GitHub web or create by exact path. If multiple intermediate commits cause temporary failed builds, verify final commit after every file is present.

## 5. Cloud checks and browser
Wait for latest GitHub Actions run to pass typecheck/unit tests/build; check Vercel deployment Ready. Sign in as admin and a team, separately (incognito or separate browser profiles). Expected:
- Module 5 header, engine snapshot displayed.
- 90:00, month 1/18, tick 0/180, waiting, zero profit/revenue/expenses/arrears, ₹10 lakh each. Team sees only own company, five zero inventory entries, two inactive lines. Admin sees 15 authorized companies.
- Registration still works; old auth check still 7/7 while waiting. Keep names blank if possible (team screen now shows engine panel before registration).
- No live start button: business actions come next. Engine's guarded clock commands are tested only via rolled-back SQL in this module.
- Send screenshots: SQL engine PASS, scheduler job history and waiting state, final GitHub Actions run, team + admin engine snapshots. Do not send passwords.

## Scope and next step
Review candidate formulas appended to GAME_SPECIFICATION.md, including the new arrears rule, cost basis and satisfaction/efficiency calculations. They preserve approved gameplay but need balance validation. Module 6 adds secured team actions, then admin test UI and gameplay. Do not treat simulated rollback checks as evidence of 15-client performance. Final testing still requires full rehearsals before February 19, 2027.
