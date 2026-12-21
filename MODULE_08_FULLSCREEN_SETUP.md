# Module 8 — Fullscreen and accessibility patch

Built on the already working Module 8 patch. Frontend only. No schema change, no new requests or animation dependencies. Admin and registration retain their normal page layout.

## Upload to the existing GitHub repository
Replace these nine files in their exact existing folders:
- src/App.tsx
- src/engine/EnginePanel.tsx
- src/business/BusinessPanel.tsx
- src/city/CityPanel.tsx
- src/city/model.ts
- src/city/draw.ts
- src/interior/GameShell.tsx
- src/interior/game.css
- src/interior/model.ts
Upload updated project documentation at root if maintaining it in repo (five .md files and this guide). Leave all other files, tests, lockfile, SQL and settings untouched. Wait for the final GitHub Actions and Vercel deployment. No Supabase step. Do not activate scheduler for this visual check.

## Expected behavior
- Registered team opens directly into an edge-to-edge game. Top and bottom HUD use auto-sized grid rows instead of fixed offsets. Body header/footer and duplicate outside-game account tools are removed only for registered team. Unnamed company can still register; admin retains original dashboard.
- Wide desktop gets compact single-row HUD, more canvas height, readable stats and 6 large bottom action buttons. Narrow viewports wrap HUD and navigation; very short screens can scroll rather than hiding controls.
- City opens at 130% in the embedded desktop view if width >=850 CSS px. Fit city returns to centered 100% overview (fit scale recalibrated for actual scene extents). Pan/zoom/Find HQ preserved. Interior fit enlarged and centered. Projection and hit calculation use shared model math so clickable regions move correctly.
- Full screen button uses the browser fullscreen API after a click; Esc or button exits. If browser denies/doesn't support it, game still fills browser viewport and message explains alternative.
- Account menu includes Refresh access, Sign out and waiting-only 7-point development check. Normal engine refresh remains visible. In case initial engine snapshot cannot load, account controls remain available on connecting screen.
- Management drawer uses substantially more central canvas area, automatically adjusts width and shows multiple cards side by side when enough width. Scrollable content, sticky feedback, close button and Escape work; switching tabs resets panel scroll to top. Business command state and protections unchanged.
- No game state mutation from viewing or fullscreen. Existing 12-second snapshot mechanism unchanged.

## Verify
1. Registered team desktop screenshot at 100% browser zoom (1366x768 and/or usual display); confirm no page scroll at normal desktop height; no HUD/canvas/footer overlap.
2. City and interior: compare initial size, Fit city, pan/zoom and click own HQ; verify clickable room labels and bottom toolbar.
3. Open Production/Finance/Workforce; comfortably read/select all controls; check larger multi-column panels with scrolling when required. Close/switch/Esc and confirm waiting-state gates.
4. Account menu: verification/refresh/sign out. Full screen/exit and window resize; check game remains responsive. Admin and unnamed registration unchanged.
5. Narrow or very short windows: no inaccessible controls, allow scroll if needed. Do not start live rehearsal just to test visual layout.
The patch was statically reviewed and packaged; browser/CI verification is required from the organizer.
