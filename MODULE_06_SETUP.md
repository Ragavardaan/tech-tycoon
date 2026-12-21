# Module 6 — Team business actions (dashboard only)

## 1. Before applying
Dedicated Tech Tycoon project, schema 5 installed, waiting session at tick 0, scheduler inactive. Existing two test company names may remain. No credentials, account re-provisioning or dependency changes.

## 2. Supabase
- SQL Editor → New query. Paste/run entire supabase/migrations/006_business_actions.sql once. Check `select public.tt_schema_version();` → 6.
- New query: paste/run entire supabase/checks/006_verify_business_actions.sql. Expected final PASS row. It uses real mapped roles, temporary names, synthetic running/paused states and rolls everything back. Do NOT activate Cron yet. If error, stop, share exact message; don't selectively skip statements. Check that waiting/tick zero and existing company names remain.
- The old 005 test assumes schema 5 and is not meant to rerun unchanged after schema 6.

## 3. GitHub upload (16 files)
Extract ZIP, upload individual files preserving paths. Replace five root documents, src/App.tsx, src/engine/EnginePanel.tsx and src/engine/model.ts. Add MODULE_06_SETUP.md, src/business/BusinessPanel.tsx, business.css, useCommand.ts, migration, test and two optional setup queries. No package.json, lockfile, CI, env or credential changes; keep all previous modules including engine.css and model.test.ts. Check the final GitHub Actions run and Vercel Ready.
Open team/admin in separate browser profiles. Expected waiting state, all controls disabled, products with lock labels, two production line controls, initial staff, prices, expansion and loan panel. Admin sees rehearsal controls but start disabled. If existing company name not visible, Refresh access.

## 4. Optional controlled browser rehearsal (only after SQL and CI pass)
Do not do these steps for the actual event. If not ready for a real short test, stop at step 3 and keep Cron off.
1. Run supabase/setup/006_prepare_rehearsal.sql as postgres. It marks fresh waiting competition as Module 6 rehearsal; retains test names and fills missing names. Verify registered 15, waiting, is_rehearsal true.
2. Turn scheduler on using:
```sql
select cron.alter_job(job_id := (select jobid from cron.job where jobname='tech-tycoon-engine-30s'), active := true);
```
3. Admin Refresh access, verify scheduler active, confirm checkbox and Start rehearsal. Use team in separate browser profile; refresh access if needed.
4. Team 01: assign Earbuds to line 1 target 100, start. Assign Smartphone or Smartwatch to line 2, start. After 1–2 ticks check work-in-progress and cash; subsequent tick shows sale/stock and profit. Change pricing; hire one employee and transfer one. Try machine and workstation upgrade if affordable. Team 02: verify independent state. Actual production first begins at next 30-second economic boundary, and revenue only after batch completes/sells. Existing batch survives stop/switch.
5. Admin pause; refresh team and verify controls disabled, clock/ticks frozen. Resume and verify progression. Monitor Cron job history and any failures.
6. Stop after a few minutes; pause using admin FIRST, confirm server paused (or finished), THEN deactivate Cron:
```sql
select cron.alter_job(job_id := (select jobid from cron.job where jobname='tech-tycoon-engine-30s'), active := false);
```
7. If you decide to end the rehearsal and clear data, run supabase/setup/006_archive_rehearsal.sql as postgres. It retains the marked old rehearsal's history and user accounts, creates fresh empty waiting competition; expected waiting / false / 0 / 15 / 0. Refresh access (or sign out/in) to see new company IDs and registration screen. This is not the official end-of-game reset. Do not rerun on a fresh non-rehearsal session. Keep Cron off.
If you want to keep rehearsal for debugging, leave it paused with Cron off instead; no new migration while paused.

## 5. Verification screenshots
Send schema 6, PASS result, final GitHub Actions and Vercel status, team controls, admin controls. Optional rehearsal screenshots: actual tick and production/sales, pause, role isolation and fresh waiting after archive. Do not share passwords.

## 6. Remaining scope
Module 6 is still the development dashboard. City and interiors (7–8), NPC (9), market (10), sync (11), production admin (12), scoring (13), visuals (14), testing (15) remain. Candidate upgrade costs, capex/loan accounting and overall balance require approval before final competition. No results are fabricated or published by this module.
