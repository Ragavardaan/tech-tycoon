# Module 11 — Near-real-time synchronization and performance optimization

Install over Module 10 / 10.1. Includes existing Market/Advisor patch for compatibility. Keeps market modal visible after submission, as approved. All gameplay rules, economic tick scheduling, RLS, login, character assets, company/interior visuals and business action idempotency remain unchanged.

## 1. Prerequisites (Supabase SQL Editor)

Run:

    select public.tt_schema_version();
    select name,status,processed_tick,is_rehearsal from public.tt_sessions
    order by created_at desc,id desc limit 1;
    select jobname,active from cron.job where jobname='tech-tycoon-engine-30s';

Expected schema 8, current session waiting / tick 0 / not rehearsal, Cron false. If still in Module 10 rehearsal, let any market settle, pause admin, disable Cron and run the original 008_archive_rehearsal.sql BEFORE migration. If a fresh waiting session has an accidental name, it is not necessary to delete any company or account. Do not clear historical rows.

## 2. Migration (once)
Execute the entire supabase/migrations/009_synchronization.sql in a new SQL query. It creates a read-only RPC and advances schema to 9. Old tt_engine_snapshot is unmodified: old Vercel build still works until frontend deploy. Run select public.tt_schema_version(); expected 9. Then execute the entire supabase/checks/009_verify_synchronization.sql as a separate query. Expected PASS and rollback. If error, stop and send the exact error; do not rerun migration after schema 9 is installed.

## 3. GitHub / Vercel
Extract ZIP. Upload src/ files to exact same paths, replacing existing files; new paths are added. Do not delete prior files, change package.json/lockfiles, artwork, AdvisorPanel.tsx, interior files or environment variables. Upload SQL/docs to repository if desired (no credentials in package). Wait for GitHub Actions and Vercel Ready; hard-refresh both admin and team. New admin header MODULE 11 and engine status conditional sync, with counters for full/light responses.
No new package, Vercel function, billing subscription, Realtime channel or Cron job.

## 4. Quick browser rehearsal
1. In Supabase SQL Editor run 009_prepare_rehearsal.sql (only marked development session, names for all 15).
2. Enable existing Cron:
   
       select cron.alter_job(job_id := (select jobid from cron.job where jobname='tech-tycoon-engine-30s'), active := true);

3. Admin Refresh access, confirm 15 names, scheduler active, start rehearsal. Open two or more teams in separate browser profiles.
4. Compare team/admin countdowns. Each should decrement every second locally and resynchronize with server on each poll. Ticks remain 30s; clock may briefly differ by polling/network latency. No client decides economic timing or settlement.
5. Check admin full/light counters: light should increase between ticks in quiet periods. Full increases on state changes, explicit refresh or at least once per minute. Apply one business action: own state should update promptly, no duplicate charge. Refresh browser and verify persistence. Use the same UUID retry mechanism if a command is unconfirmed; do not send a different action until resolved.
6. Start production, expand if desired and verify staffing text: 5–7 production employees = 2 lines, 8–9 = 3. Warehouse, stock target, unpaid bills, machine upgrade and cash reasons refer to latest confirmed data, not a guarantee of next tick. Upgrade or reassign may change capacity.
7. Launch an unused market; both teams should see same title/options normally within 4–5 seconds plus network latency. Confirm choice; modal stays visible until shared deadline and scheduled settlement. Admin submitted count updates. Pause during an event, compare frozen clocks, resume, settle.
8. Disconnect one team (browser DevTools Offline or turn off network on that team device briefly). Expect connection lost, stale values, disabled manual mutations, no repeated snapshot request flood. Reconnect: auto-refresh and recover correct state. Test during event too, recognizing that disconnected time counts toward server deadline. Do not test with official participants.
9. If testing hidden tabs, return to game; state catches up on focus/visibility. Leave a team idle for >60s; see automatic state updates. 
10. After testing wait for any active event to resolve; pause, deactivate existing Cron:
    
       select cron.alter_job(job_id := (select jobid from cron.job where jobname='tech-tycoon-engine-30s'), active := false);

11. Run 009_archive_rehearsal.sql if finished. Expected new waiting session, false rehearsal, 0 tick, 15 companies, 0 registered. Do not use earlier 008 setup scripts at schema 9.

## Technical design / resource estimates
Foreground active polls every 4s after response plus 0–500ms jitter. Waiting/paused/finished: 8s; hidden: 12s; reconnect/backoff ~2,4,8,16,20s cap plus jitter, immediate online recovery. Existing 12s account/session discovery remains. Max one snapshot request per mounted game; manual refresh during flight queues a fresh follow-up. Explicit action refresh obtains full authoritative state. No automatic mutation retries; existing sessionStorage UUID mechanism preserves uncertain transactions for exact retry. A cached snapshot is in memory only, scoped to the logged-in session, and never restored across account changes. Full refreshes on remount and every 60s guard against stale state. 
Read-only conditional RPC uses role/account-scoped revision with own company versions, status, tick, market announcement/own choice (admin aggregate count), offer and marketing expiration, scheduler for admin. Revision does not expose opponent information; authorization is checked on every call. Snapshot body is omitted when unchanged, reducing heavy JSON construction and response bytes, not eliminating network calls. Stats count JSON bytes for sync RPC only (not total transfer).
A simple baseline 16 x 5400/4 = 21,600 sync calls over 90min (before jitter, latency and action refresh). Account checks add about 7,200 reads (16 x 5400/12). Quiet periods may require only ~16 x 180 = 2,880 tick-driven full snapshots plus initial/forced refreshes; actual full count depends on business actions and market transitions. No promised percentage saving or free-tier guarantee. Test actual payload, CPU, latency, error rate and egress in Module 15. 
No local app execution, deployment, SQL or tests performed by assistant; SQL rollback and CI are required. Near-real-time polling is not instant broadcast; 60s market deadline remains authoritative and shared. Local clock extrapolation capped at 8s, frozen on stale/paused status. 
