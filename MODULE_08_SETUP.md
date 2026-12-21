# Module 8 — Interactive Company Interiors and Game HUD

## Prerequisites
Module 7 working (organizer confirmed). Database schema 6. No database migration, scheduler change, new package, auth provisioning or secrets. Keep the waiting competition waiting during initial verification.

## Upload (GitHub website, no terminal)
Download and extract Tech_Tycoon_Module_08.zip.
- Existing repo root: replace ARCHITECTURE.md, CHANGELOG.md, GAME_SPECIFICATION.md, PROJECT_STATUS.md, TESTING_STATUS.md; add MODULE_08_SETUP.md.
- src: replace App.tsx.
- src/city: replace CityPanel.tsx only. Keep city.css, draw.ts, model.ts, model.test.ts.
- src/engine: replace EnginePanel.tsx only. Keep engine.css, model.ts, model.test.ts.
- src/business: replace BusinessPanel.tsx only. Keep business.css and useCommand.ts.
- src: add the entire extracted interior folder (GameShell.tsx, InteriorScene.tsx, model.ts, model.test.ts, draw.ts, game.css). If folder drag is unavailable, create src/interior/GameShell.tsx via GitHub Add file then upload the other five files within src/interior.
- Do not delete files, change dependencies/lockfile or upload private account files. Intermediate commits may fail until all imports are uploaded. Run GitHub Actions on the final commit. Wait for TypeScript, Vitest and build success, then Vercel Ready. Do not run SQL for this module.

## Initial browser check (waiting session, no company name required)
1. Team sign-in shows company interior. Existing register form remains for unnamed companies. All cash/profit/time/month/tick/level/staff/stock/satisfaction/efficiency indicators now appear within the game frame. Admin login continues to display existing monitoring and rehearsal controls.
2. Verify two production machines in a fresh level 1 company, sales and operations workstations, warehouse and employees. Room labels show actual snapshot data. Characters and crate count are representative illustrations, not exact one-to-one physical inventory figures (actual text counts are exact).
3. Click Production, Sales, Operations and Warehouse room labels. The corresponding in-game panel opens. Footer shortcuts include Workforce and Finance. Verify every existing action is present: start/apply/stop, machine upgrade, pricing for products, hire/transfer, all workstation upgrades, expansion, loan and repay. All actions stay locked while waiting. Escape or close returns to the floor; footer can switch panels. Finance shows full revenue/expense/profit/cash/arrears/satisfaction/efficiency and expansion/loan.
4. City map opens the existing Module 7 city inside the same HUD. Drag, zoom, Fit city, Find HQ and building click remain available. Enter HQ returns to interior. No opponent info.
5. Resize window; footer and floating department labels remain usable. Keyboard focuses buttons. Canvas failure shows text fallback while toolbar remains usable. Check reduced motion and animation controls. In waiting state the interior is static; motion only while running. City traffic retains M7 behavior.
6. Optional Network tab: compare 36s on city and interior without manual refresh or window focus changes. Existing snapshot + latest session checks remain; panels/rendering introduce no API polls. No requests for moving characters, machinery, crate graphics or viewport navigation.
7. Verify administrator roster, refresh, and existing dev access check. No names, no new records or clock ticks from navigation.

## Real business verification (next integrated rehearsal)
No need to start rehearsal simply to see the interior. Use the existing M6 rehearsal preparation/start/pause/archive instructions if you choose to test actual actions now, with Cron active only during the marked rehearsal. Do not change schema or force company levels using SQL.
- Open production, configure two lines, confirm a new batch on the snapshot: actual product and quantity in drawer, in-flight indicator and tick-derived progress bar in scene. Progress is based on server elapsed and rounded product duration (not client motion); paused or disconnected graphics stop and snapshot values freeze.
- Verify pricing, hiring, transfers, machine/workstation upgrades, company expansion, loan/repay gates work using existing RPC and retry receipt. Upgrade completion changes machine, workstation or building appearance, and expansion adds real newly installed lines once snapshot confirms.
- While a request is in flight or uncertain, switch panel or city; the single command instance and retry UUID continue to exist, with feedback/retry accessible in drawer or toast. A status/profile reload can reconstruct the UI; retry UUID supported by existing sessionStorage.
- Pause, disable Cron, archive with existing M6 script when finished. Full 15-client parallel testing, active server metrics, NPC, markets, final scoring and repeat rehearsals remain pending.

## Design scope
Original isometric Canvas 2D cutaway company (no external assets, new dependencies or remote animation API). A fixed world view avoids complex cameras in the interior; city retains pan/zoom. Actual number of production machines determined by installed line rows; workforce avatars and warehouse crates capped and representative for performance. Room labels and HUD use server values. Workstation levels change rendered equipment styling. Company expansion adds real machines; room layout itself fixed, not a new map per level. No player walking/physics, no NPC advisor or market prompts yet. Those depend on future modules. All controls and indicators live inside the game frame; account login/registration/sign out and development checks remain outside.
