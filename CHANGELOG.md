# Changelog

## Module 4 — accounts and waiting room (deployed; core checks observed)
- Dashboard-only 16-account provisioning template; seeds identical company state and opening ledger.
- Fixed username/password sign-in via internal Auth emails, persistent session, role-derived hash routing, read-only waiting rooms and logout.
- SQL isolation and publication rollback checks, provisioning checks, real browser access diagnostic and routing tests.
- No new dependencies; schema revision adds guarded naming and reset RPCs.

## Module 3 — database foundation (user verified)
- Added atomic schema migration for 21 API tables, 7 internal tables, constraints, indexes and reference data.
- Added explicit read grants, RLS policies and private authorization helpers, with no client writes.
- Added a schema version health RPC and a minimal live connection check to App.tsx.
- Added SQL verification and project record documents.
- No dependency or lockfile changes. No accounts, game sessions, business RPCs, scheduled jobs or Realtime configuration added.

## Module 2 — initialization (user verified)
- Vite/React/TypeScript/Phaser/Supabase dependencies, reference game config, setup UI and CI.
- GitHub Actions npm 10 dependency resolution failure addressed by npm 11 upgrade. User successfully ran the cloud checks and deployed to Vercel.

## Module 4 revised requirements (user approved)
- Fixed usernames team01–team15 and admin; preassigned unique passwords, private credential list never committed. No signup. Supabase email identifiers are internal only.
- Teams register only a unique 2–40-character company name once while waiting. New company names are NULL before registration; duplicate names within a session rejected case-insensitively. Future administrator start must require 15 named companies.
- Admin-controlled reset after explicit final result publication (requires all 15 results and no open market). Old session/results remain archived. New waiting session with same user mappings and slots, fresh company IDs and equal initial resources, unnamed companies, no loans/research/marketing/events/results. Reset retry idempotent via unique parent session. Team clients discover new session via lightweight 12s polling / focus / refresh; later replace with synchronized notifications.
- Schema 4 migration and reset/registration rollback tests passed in user screenshots. Actual game end, publish and full reset lifecycle pending Modules 12–15. Do not claim verification yet.

## Module 5 — simulation engine (prepared, pending user verification)
- Schema 5: server clock, bounded deterministic tick processor, private ledger helper, upgrades completion, manufacturing, inventory, sales, monthly expenses/arrears and proposed efficiency/satisfaction.
- Admin-only start/pause/resume RPC with retry receipts; member-only snapshot RPC. Read-only engine diagnostics in team/admin views.
- Separate 30-second Supabase Cron setup and scheduler history check. Rollback simulation tests exercise full 180 ticks, not actual live competition.
- No new dependencies, CI changes, credential files, client write grants or final scoring. Do not run the real competition yet.

## Module 6 — actions and development rehearsal (prepared)
- Add guarded team RPC, idempotency receipt, equipment/hiring config, loan accounting and server-scoped snapshot details.
- Add production, target, price, workforce, equipment, expansion and emergency loan controls. Add rehearsals-only start/pause/resume to admin.
- Add rollback test and optional privileged SQL preparation/archive helpers. No real deployment, local application execution or tests by assistant.

## Module 7 — Interactive Isometric City
- Added original isometric Canvas 2D city: static anonymous district, own level-dependent HQ, roads, park and animated traffic.
- Added city/business navigation, mouse/touch pan, zoom, fit, focus, keyboard shortcuts, pause motion, fallback.
- Shares current authorized snapshot; business panel mounted while map open. No additional polling or server calls.
- No database migration, dependencies or changes to gameplay. User CI and deployment pending.


## Module 8
Module 8 — Interactive Company Interiors and HUD: replaces team dashboard presentation with company scene and embedded city; HUD, in-game management drawers, local illustrative workers/machines/warehouse, real line progress and level styling. Keeps single business command state, exact membership scope, no new polls/database/dependencies. CI and live verification pending.


## Module 8 fullscreen revision
Module 8 fullscreen patch: replaced fixed offsets and width cap with viewport layout, enlarged views and controls, added optional native fullscreen, moved account access actions into HUD, wider multi-column management drawers.


## Module 9 — NPC Business Advisor
Shared private opportunity schedule; optional marketing/research, secure accept/decline, costs and effect records, team-scoped snapshot, in-world advisor and drawer. No new dependencies, polling, client privileges or official competition control. Source/ZIP prepared only.

## Module 10
- Market catalogue, shared timer, role-scoped trigger and submit, defaults, settlement, pause/resume, advisor window protection, admin preview, immersive decision dialog and private result receipt.
- Preserve Module 9 character, advisor dialogue and interior label patches. No changes to AdvisorPanel, InteriorScene, draw, or global game styles. Active snapshots 4s, idle 12s.
