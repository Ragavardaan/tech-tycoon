# Module 10 — Market Situation Engine
Dashboard-only installation. Apply on top of working Module 9 and its advisor, character and interior-label patches.

## What this module changes
- 15 predefined market situations; 3 choices; shared 60-second decision window; no repeat or overlap.
- Administrator trigger/preview during marked development rehearsals, with 15-team response counter. Official start remains disabled until Module 12.
- Automatic in-game alert in city or HQ, countdown, confirmation, private result. No changes to character art, advisor name, labels, city layout or other player management actions.
- During decision window, manual company actions and advisor acceptance are blocked on server; normal scheduled production, sales, upgrades and bills continue. Existing advisor offer time extended by 60s (bounded at game end); new dispatch deferred.
- Default option 3 for no reply, and fallback option 3 for an invalid/unaffordable option at resolution. Paid responses and conditional grants affect actual cash and profit, satisfaction clamped 0–100. All amounts/criteria disclosed in option text. Candidate values must be balanced.
- Decision cutoff exact in simulation seconds. Settlement by existing 30-second server Cron; the outcome and business unlock may display up to one scheduler interval plus network/catch-up after cutoff. No client can extend decision time. Admin pause freezes both clocks; resume restores market decision state.
- Active snapshot period 4s instead of 12s; no new independent market poll or Cron job. Network delay can shorten visible decision time, so test on event Wi-Fi (Module 11 sync and load optimizations remain pending).

## Step 1 — Check prerequisites (Supabase)
Current development session must be waiting at 0 ticks, no running/paused/open event, Cron OFF. Schema must equal 7. If an older marked rehearsal is still paused or running, finish/archive it with Module 9 tooling before migrating. No credentials or Auth changes.
Run:

    select public.tt_schema_version();
    select name,status,processed_tick,is_rehearsal from public.tt_sessions order by created_at desc,id desc limit 1;
    select jobname,active from cron.job where jobname='tech-tycoon-engine-30s';

Expected: 7, waiting / 0, scheduler false. Stop if any differ.

## Step 2 — Install database migration
Open Supabase SQL Editor → New query. Copy the **entire** file:
supabase/migrations/008_market_engine.sql
Run once. Verify with a separate query:

    select public.tt_schema_version();

Expected **8**.
Then New query: copy and run **entire** supabase/checks/008_verify_market_engine.sql. Expected final PASS row. SQL test uses preexisting mapped accounts with synthetic clock and rolls back all fixture changes. Cron remains OFF. If any error, stop and share exact error message. Do not rerun migration if version is already 8.

## Step 3 — Upload files to GitHub
Extract ZIP, upload root contents preserving paths. Same-path files replace old versions, new paths added. Do not delete existing files, especially Module 9 art, AdvisorPanel.tsx/css, InteriorScene.tsx/css, draw.ts and game.css. No environment, dependency, lockfile or Vercel changes.
Wait for GitHub Actions green (typecheck, tests, build) and Vercel Ready. Sign in as admin and team in separate browser profiles. Waiting admin sees Market situations but cannot launch; team retains existing fullscreen visuals.

## Step 4 — Real short rehearsal (recommended)
1. Run supabase/setup/008_prepare_rehearsal.sql as postgres. Verify 15 registered and M10 rehearsal label. Existing test names retained; remaining names filled.
2. Enable existing scheduler, do not create a new one:

       select cron.alter_job(job_id := (select jobid from cron.job where jobname='tech-tycoon-engine-30s'), active := true);

3. Admin Refresh access; confirm 15/15 names, tick 0 and scheduler Active. Check development rehearsal box, start. Team01 and Team02 sign in, enter HQ or city; start production before market event.
4. Admin Market situations → select Festival shopping rush → preview options → check broadcast confirmation → Launch market situation. Both team browsers should see same event automatically (normally within one 4s polling interval + network). No page reload or fullscreen exit. HUD stays visible and existing automatic production continues.
5. Team01 choose paid response or conditional response, confirm. Ensure cannot edit it. Team02 allow timer to expire without submitting. Admin should show 1/15 submitted. Do not try to manually close market; deadline shared.
6. At zero, wait for scheduled settlement (usually up to 30s + poll). Both see own outcome; no other's choices or finances. Verify cash/profit/satisfaction and production. Nonresponders get option 3. Same scenario can no longer be launched.
7. Trigger Quality assurance alert. During decision, pause rehearsal from admin. Wait >60 real seconds and verify game and market timer freeze, resume and verify event continues with remaining time. Team02 try conditional option without enough operations employees and verify fallback. Check browser refresh/relogin before submitting; UI must recover server state. Test eligible and ineligible criteria; for paid option verify insufficient funds fallback in a controlled rehearsal.
8. Optional: wait until NPC offer appears, trigger another situation while offer valid; existing offer gains 60s to restore lost time (game-end cap), no acceptance mid-market. Verify all normal actions unlock after settlement.
9. To finish, wait for any open market to resolve **before** pausing; if paused during market, resume and let resolve. Pause via admin (or natural finish), verify no open event, turn Cron OFF:

       select cron.alter_job(job_id := (select jobid from cron.job where jobname='tech-tycoon-engine-30s'), active := false);

10. Run supabase/setup/008_archive_rehearsal.sql only if done. Archives marked M10 rehearsal and creates fresh waiting session (waiting / false / 0 / 15 / 0). Does not delete history, reset Auth or use official competition reset. Do not use older setup scripts after schema 8.

## What to send back
Schema 8 result, PASS row, GitHub Actions and Vercel status, admin launch panel, team active decision and result, timeout result/pause-resume if possible, and archive result. Do not share credentials.

## Before official event
These 15 scenario descriptions, numerical amounts and conditions are proposed M10 balancing values; they do not change base price/salary/research formulas. Rehearse to calibrate satisfaction and cash impacts. No current supply, demand, batch, inventory or efficiency mutation outside existing production engine; market choices directly affect cash/profit and satisfaction with company-specific eligibility. Trigger spacing and order are organizer-controlled. Recommend 10–15 over full 90 minutes, avoid clusters and avoid final minute. 4s snapshot polling increases active snapshot calls approximately 3× relative to Module 9 (roughly 21,600 calls across 16 clients over 90 active minutes before extra action refreshes). Measure response sizes, Supabase database load, network and quotas in Module 11/15; no assertion that current free tier is production-ready. No app, SQL, tests or deployment executed by assistant; runtime verification required.
