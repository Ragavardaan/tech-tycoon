# Module 9 — NPC Business Advisor (dashboard-only installation)

## 1. Preconditions
- Module 8 fullscreen patch installed and working. Database schema 6.
- Dedicated development Supabase project, waiting session, zero processed ticks. Existing company name(s) allowed.
- Engine Cron inactive. No official game, no account recreation, no environment variable or dependency changes.

## 2. Supabase SQL Editor
1. New query. Paste entire `supabase/migrations/007_npc_advisor.sql`, run once.
2. New query: `select public.tt_schema_version();` → **7**.
3. New query. Paste entire `supabase/checks/007_verify_npc_advisor.sql` and run. Expected final single PASS row. Test uses rollback-only fixtures on mapped accounts; does not turn on Cron and preserves current waiting session and names. If any error, stop and send the exact error; do not skip lines or rerun migration if schema is already 7.
4. Leave Cron off for frontend upload.

## 3. GitHub
Extract ZIP. Upload the contents to the repository root, preserving the folder paths. Same-path files replace previous versions; other existing modules stay in place. Upload all files in the ZIP, including root docs and supabase files, but SQL files in GitHub alone do not run the migrations.
Wait for final GitHub Actions (typecheck, tests, build) and Vercel Ready. No package or lockfile changed. Sign in as a team and enter HQ. Advisor figure and shortcut must be visible. Clicking either opens the Advisor panel. Waiting state has no pending offer. Existing navigation, full screen, city, drawers and account menu should still behave normally.

## 4. Optional real rehearsal after SQL + CI PASS
1. Run `supabase/setup/007_prepare_rehearsal.sql` (postgres). This retains existing test names, fills empty names and marks session as M9 rehearsal; verify 15 registered.
2. Activate the existing scheduler (do NOT create a new Cron job):
```sql
select cron.alter_job(job_id := (select jobid from cron.job where jobname='tech-tycoon-engine-30s'), active := true);
```
3. Admin Refresh access, confirm scheduler active, tick 0, check development rehearsal confirmation and start. Team01 and Team02 in separate browser profiles. Start production and monitor cash.
4. First advisor offer should arrive between 6 and 8 active real minutes, plus server tick/snapshot delivery delay. No explicit browser refresh required. Gold “New advisor offer” button/marker. Both teams start with equivalent offer type and product if they have the same unlocks/research history. Open advisor. Inspect price, effect, expiry. Team01 accept if affordable; Team02 decline. Check cash, expenses and effects; refresh and ensure no repeat charge.
5. The second offer arrives 6–8 active minutes later. Let offer expire in one team and verify it disappears/does not charge. For marketing, compare sales before/after where stock is available (campaign starts next tick and runs eight ticks; demand is not guaranteed sales). For research, verify effect remains in completed list.
6. Pause while an offer is open if possible. Ensure timer freezes and controls are disabled; resume and verify. Check Cron history for failures. No new polls should be added beyond the existing snapshots/access refresh. Test on fullscreen and a smaller screen.
7. To finish, pause via admin FIRST (or let naturally finish). Verify paused/finished. Then turn Cron OFF:
```sql
select cron.alter_job(job_id := (select jobid from cron.job where jobname='tech-tycoon-engine-30s'), active := false);
```
8. Run `supabase/setup/007_archive_rehearsal.sql` only if done testing. It archives the marked M9 rehearsal, expires any open offers, retains accounts/history, creates a fresh waiting session (waiting / false / 0 / 15 / 0). Refresh access and register again as needed. Do not run old M6 setup scripts after schema 7. Do not use rehearsal procedures for the official event.

## 5. What to send
Schema 7 result, PASS row, final Actions and Vercel status, advisor waiting/offer/accepted screenshots. If doing live rehearsal, send paused/archived results too. No credential screenshots.

## 6. Limits / design decisions
Marketing vs research is 50/50, with three equally likely research types. Identical shared random sequence, different products only where eligibility differs. Research permanent for session; no completed same-product/type repeats. Offer countdown based on confirmed snapshot (up to ~12s stale in normal network conditions), server enforces actual deadline. Pauses freeze simulation seconds; market windows defer new offers, existing offers use their normal deadlines (Module 10 will verify combined timing). No guarantees about production-scale load yet. M10 market, M11 sync, M12 admin, M13 scoring, M14 polish, M15 full testing remain. Official start still disabled.
