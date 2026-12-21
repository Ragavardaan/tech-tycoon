# Module 7 — Interactive Isometric City

## Prerequisites
Module 6 deployed, SQL schema 6. Latest competition waiting, tick 0, no registration, Cron inactive (confirmed in organizer screenshots). This is a frontend-only patch; no new migration, cron job, auth account, secret, package, lockfile or deployment setting. Do not delete the existing repository or upload private account files.

## Upload via GitHub website
1. Download and extract Tech_Tycoon_Module_07.zip.
2. Go to the existing Tech Tycoon GitHub repository, main branch.
3. Upload/replace the five updated root documentation files and add MODULE_07_SETUP.md.
4. Navigate to the existing src directory. Upload App.tsx (replace).
5. Navigate to src/engine and upload EnginePanel.tsx (replace). KEEP model.ts, model.test.ts and engine.css.
6. Navigate to src and use Add file → Upload files, drag the entire extracted city folder into the upload area. Inspect the preview paths: src/city/CityPanel.tsx, city.css, draw.ts, model.ts, model.test.ts. If folder drag is not supported, create src/city/CityPanel.tsx using Add file → Create new file, then upload the other four files from within src/city.
7. Commit changes to main. Wait for GitHub Actions TypeScript, Vitest and build checks. If a check fails, send the full error; do not change SQL. Intermediate commits may fail while not all required files are uploaded; final commit must pass.
8. Wait for Vercel production deployment for the final commit. Open the existing deployed URL and hard-refresh once.

## Browser verification (no rehearsal necessary for initial checking)
- Sign in as a team with existing credentials. No need to register a name just to preview.
- Current waiting session is 90:00, month 1, tick 0. Open City map. See the local technology district with 14 anonymous office buildings, 1 park and highlighted own HQ.
- Verify drag (mouse or touch), zoom +/−, Fit city, Find HQ, keyboard arrows/+/-/Home, keyboard Enter. Click the highlighted building or Enter company to open the existing business dashboard.
- Check city traffic Pause/Animate; operating system reduced motion starts with motion off. No traffic motion while paused, stale, or document hidden. Reopening city resets camera to overview. Buildings are decorative; do not infer team activity or rankings.
- Check browser narrower window and 100% zoom; page remains usable. If canvas is unavailable, Enter company remains usable.
- Business controls stay gated in waiting status, registration remains independent. Admin page stays unchanged; no city map in admin role.
- Browser DevTools Network (optional): let a team view sit for 36 seconds on dashboard and then city, without manual refresh or changing browser focus. Existing tt_engine_snapshot and latest-session polls continue; city must not introduce additional API calls. Static JS/CSS may download at load, not per frame.

## Level 2 and 3 visual verification
The authoritative snapshot level controls the HQ. Nothing is upgraded by viewing the city. Only completed upgrades change its appearance; pending expansion shows remaining simulation time. There is no preview button to fake a level and no database mutation in the city.

A real upgrade check can be scheduled in the next integrated development rehearsal: use existing 006_prepare_rehearsal.sql, with correct clean waiting state and Cron setup per Module 6 instructions. Start through admin, operate the company dashboard, complete company expansion, open city, confirm larger HQ at Level 2 (and Level 3 if affordable). Do NOT start the official event or run an arbitrary update to the database to force a level. After optional rehearsal, pause, disable Cron, archive via 006_archive_rehearsal.sql. This is optional now; after basic visual testing keep the official session clean.

## Design decisions
- Original Canvas 2D isometric scene rather than detailed 3D meshes or heavy remote image textures. No new libraries. Resolution caps pixel ratio at 1.5; traffic 12 FPS, independent of economic ticks. Animations pause with visibility, pause or stale state and stop on view exit. City has no imports of Supabase or business write APIs.
- The world is the same fictional district for every player. Office scenery never follows actual opponents' IDs, metrics, status or levels. Own HQ is selected by exact authorized membership company ID, rendered only from existing snapshot.
- City starts as an optional view for unnamed teams; registered waiting teams open in city, running status opens dashboard after profile reload. Switching views during a mounted session does not unmount the existing business controls or discard a pending command. Status changes can still remount the profile as before; existing retry receipt behavior preserved.
- Cash/status/level/upgrade progress are existing snapshots, not estimates from animation. City is not a true interior yet. Module 8 adds department interiors; Module 10 adds citywide market events. Module 11 will consolidate/offset the existing network polling; no changes to server timing here.
- Current schema stays 6. Existing scheduler remains inactive until deliberately preparing a rehearsal.

## Expected verification evidence
1. GitHub Actions final green checks and Vercel Ready.
2. Team City map screenshot full city, Find HQ zoom screenshot, Business dashboard screenshot.
3. Admin interface still working.
4. Optional later: completed Level 2/3 headquarters and network count comparison. Actual 15-team stress and end-to-end test remain pending.
