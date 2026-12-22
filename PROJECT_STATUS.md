# Project status

- Module 0: approved requirements.
- Module 1: approved v4.1; numerical balance and exact formulas still subject to validation.
- Module 2: user screenshots confirmed GitHub Actions success and deployed foundation screen at https://tech-tycoon-teal.vercel.app (configuration format only).
- Module 3: user verified migration, 15/15 SQL checks, browser role checks, GitHub Actions, deployment and Connected · Schema 3. Complete.
- Module 4: User screenshots confirm database role/registration/reset checks, real team and admin login, company registration, roster synchronization, 7/7 browser access checks for tested roles. User moved to Module 5; cleanup and confirmation of remaining provisioning rows/session persistence/duplicate browser rejection should be recorded.
- Module 5: User confirmed schema 5, full 180-tick rollback check, 30-second Cron successes, Cron deactivated, team snapshot correctly deployed. Admin snapshot and final CI result not separately shown.
- Module 6: User verified rollback tests, live team actions, company expansion, administrator pause and archive. Fresh waiting session: 15 companies, zero registered, tick 0; Cron inactive. Full multiplayer/loan/resume and balance validation remain pending.
- Module 7: User confirmed interactive city works. User requested HUD panels inside environment. Schema remains 6.
- Module 8: Game HUD and interactive interiors frontend patch prepared; user verification pending. No schema change.
- Module 9: NPC advisor patch prepared (schema 7); user verification pending.
- Module 10: Market engine.
- Module 11: Multiplayer synchronization.
- Module 12: Admin control panel.
- Module 13: Evaluation and results.
- Module 14: Visual polish.
- Module 15: Full testing, deployment, rehearsals.

Authoritative reference: GAME_SPECIFICATION.md and ARCHITECTURE.md; see TESTING_STATUS.md. Do not replace prior CI, lockfile or settings.

## Module 4 revised requirements (user approved)
- Fixed usernames team01–team15 and admin; preassigned unique passwords, private credential list never committed. No signup. Supabase email identifiers are internal only.
- Teams register only a unique 2–40-character company name once while waiting. New company names are NULL before registration; duplicate names within a session rejected case-insensitively. Future administrator start must require 15 named companies.
- Admin-controlled reset after explicit final result publication (requires all 15 results and no open market). Old session/results remain archived. New waiting session with same user mappings and slots, fresh company IDs and equal initial resources, unnamed companies, no loans/research/marketing/events/results. Reset retry idempotent via unique parent session. Team clients discover new session via lightweight 12s polling / focus / refresh; later replace with synchronized notifications.
- Schema 4 migration and reset/registration rollback tests passed in user screenshots. Actual game end, publish and full reset lifecycle pending Modules 12–15. Do not claim verification yet.


## Module 8 fullscreen revision
Module 8 user screenshot confirms functioning city/HUD; user requested larger uncluttered viewport. Fullscreen/accessibility patch visually confirmed by user screenshots (city, interior and five management panels). Live actions and small-display checks remain pending.


## Module 9 
Schema 7 migration, rollback test, optional development rehearsal preparation/archive, and fullscreen advisor UI prepared. No user deployment/runtime verification yet; continue only after SQL PASS, GitHub CI, Vercel and browser checks.

## Module 9 / Module 10 status update
User screenshots confirmed Module 9 rollback PASS, CI success, and visual advisor and character/interior-label patches. User confirmed the last layout looks perfect. Real full-team endurance remains pending.
Module 10 patch prepared with schema 8. Await migration, rollback check, GitHub CI, Vercel, browser rehearsal including timeout/default, private outcomes, scheduled production, pause/resume, advisor coexistence. Official competition start and final scoring still deferred to Modules 12–13. No deployment performed by assistant.

## Module 10 / 11 update
User confirmed Module 10 market display and submission work, and elected to keep the decision dialog until the shared window ends. Module 11 conditional sync (schema 9), local clock projection, reconnect handling, admin metrics and production capacity explanations prepared. Await schema verification, GitHub CI, Vercel and live multi-team rehearsal. Full 15-team endurance and hosting quota measurements still pending Module 15.

## Module 11 verified / 12 prepared
Module 11 SQL rollback and GitHub Actions 36/36 pass, multi-team live synchronization, market choice and settlement, pause/resume, reconnect and hard-refresh advisor fix confirmed by user screenshots. Rehearsal archived to 15 unnamed companies, tick 0, waiting.
Module 12 adds configurable 15–120 min (5-minute steps), 15–17 teams, reserve Auth logins, admin official control and early end, server-side dynamic time limits and snapshot checks. Migration, rollback test, CI tests and rehearsal workflow prepared; awaiting user verification. Module 13 scoring/publishing and full load test remain pending.
