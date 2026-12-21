# Technical architecture

React + TypeScript + Vite + Phaser (browser), hosted on Vercel. Supabase Auth, PostgreSQL and RPC as authoritative backend. Supabase Realtime later, scoped to approved rows or private channels. GitHub Actions builds and checks the application. Use dashboard-only development; never require local CLI commands.

## Database foundation
All game tables use tt_ prefixes in public. Internal tables use tt_private (never exposed). Session-owned rows use session_id and, where relevant, company_id with composite foreign keys to stop cross-session references. A single live competition per database is supported; old completed sessions remain. Membership ties a Supabase auth.users UUID to one role per session, at most one admin and one participant per company, 15 slot IDs. Provisioning and authentication in Module 4. No rows representing actual accounts or competition are seeded.

Public tables:
- Rules, levels, products, pricing: authenticated mapped-user read only.
- Sessions and triggered market announcements/options: shared with session members.
- Memberships: own row or session admin.
- Companies, inventory, workforce, production lines, workstations, upgrades, opportunities, marketing, research, loans, transactions, market decisions: owner team + session admin.
- Results: session admin only until results_published, then session members can read the finalized result snapshot (not other company rows).

Private tables:
- schema_version: health RPC marker.
- npc_schedule: shared schedule and hidden future product order.
- market_templates and market_template_options: hidden scenario definitions/effect specifications. Actual 15 definitions implemented Module 10.
- action_receipts, tick_runs: durable retry/tick deduplication storage; algorithms Module 5.
- admin_audit: administrator action audit trail; writes Module 12.

All public game tables have RLS and explicit SELECT-only grants to authenticated; no anonymous access. All private tables RLS/no client grants. Security-definer authorization helpers are in private schema, with exact qualified names and empty search_path; their owner must remain trusted postgres. The health RPC deliberately returns only integer schema version 3. Do not force RLS on those helpers' underlying tables without reviewing the ownership/bypass model. No browser role can directly mutate game data—even an admin browser. Admin RPCs will authorize using database membership. Never trust a client company ID or user metadata.

## Future engine contracts
- Central server scheduler (planned Supabase Cron, one short recurring job, feasibility verified in Module 5) processes due ticks and deadlines even if every client disconnects. Do not tie scheduler to browser timers. Use session locks and deterministic ordering; catch up missed ticks from active elapsed time. 30 seconds is economic cadence; check deadlines at a suitably shorter interval, or derive deadline decisions from server time regardless of scheduler delay.
- Session active seconds = elapsed_at_anchor_seconds + elapsed from clock_anchor_at while running/market_event, clamped at 5400; while paused use accumulated time only. processed_tick is last fully committed tick. Open market event row distinguishes paused market from ordinary pause. Use authoritative clock and locked session state for all actions.
- Receipts must compare request payload and action on retry, return same committed result, reject key reuse for different payload. Tick, all affected companies, ledger, counters and receipt committed atomically. Use deterministic ordering/locking. Only server may create ledger records.
- Cash remains nonnegative; define payroll/expense shortfall behavior in Module 5, not by dropping expenses silently. Profit excludes loan proceeds and principal repayment; interest handled consistently. Cost basis and valuation rules validated in Module 5/13. All aggregates, inventory capacity, employee/line caps, product unlock, construction completion, one-time research, loan eligibility, and deadline correctness need transactional RPC checks. Schema constraints alone cannot enforce cross-row or time-dependent business rules.
- No game writes were implemented in Module 3. Dynamic configuration and thresholds are finalized before a session starts; no in-session changes. Future migrations must explicitly revoke automatic grants and enable RLS before committing, restrict all function EXECUTE (public defaults matter), and expose only intended RPCs. Do not expose market effect formulas, future NPC schedules or private decision data in client bundles or event broadcasts.
- Module 3 introduces exactly one anonymous read-only RPC for setup connectivity; later remove or update it if needed.
- One account can belong to historical sessions; active session is unique. Exact provisioning in Module 4. Final publication is explicit and irreversible for that session under normal controls; new competitions use new rows, never destructive reset in production.

## Module 4 account integration
Database schema marker advances to 4; frontend build is Module 4.1. Auth accounts are created through the dashboard only. The one-time setup template resolves confirmed Auth users by exact organizer-specified email, stores UUID membership mappings, and initializes a waiting rehearsal competition atomically. All production lines begin inactive; five zeroed inventory rows exist for each company, while future server actions enforce unlock levels. Opening capital is not profit. Login uses Supabase email/password and session persistence; frontend verifies current Auth user and retrieves only mapped sessions and database-authorized company records. Hash routing avoids extra Vercel rewrite configuration and dependency changes. The role guard is not the security boundary: RLS protects reads and all direct writes remain prohibited. No signup, user-controlled role assignment, exposed admin secret or gameplay mutations. Browser verification queries deliberately test unfettered-by-company reads using real JWTs; a separate SQL transaction tests unpublished and published result fixtures and rolls back.

## Module 4 revised requirements (user approved)
- Fixed usernames team01–team15 and admin; preassigned unique passwords, private credential list never committed. No signup. Supabase email identifiers are internal only.
- Teams register only a unique 2–40-character company name once while waiting. New company names are NULL before registration; duplicate names within a session rejected case-insensitively. Future administrator start must require 15 named companies.
- Admin-controlled reset after explicit final result publication (requires all 15 results and no open market). Old session/results remain archived. New waiting session with same user mappings and slots, fresh company IDs and equal initial resources, unnamed companies, no loans/research/marketing/events/results. Reset retry idempotent via unique parent session. Team clients discover new session via lightweight 12s polling / focus / refresh; later replace with synchronized notifications.
- Schema 4 migration and reset/registration rollback tests awaiting execution by user. Actual game end, publish and full reset lifecycle pending Modules 12–15. Do not claim verification yet.
