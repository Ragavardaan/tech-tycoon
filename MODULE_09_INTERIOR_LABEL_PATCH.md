# Module 9 — Interior label placement patch

Apply after the Character and Dialogue Patch.

Upload the three files to the matching GitHub paths:
- src/interior/InteriorScene.tsx (replace)
- src/interior/InteriorScene.css (new)
- src/interior/draw.ts (replace)

The department and advisor buttons now sit in reserved side columns, outside the building but inside the game viewport. On narrow screens they sit below the scene. The canvas uses a shared background and automatically resizes to its available space. Floor clicks, button actions, offer indication and live data remain intact. Machine labels and batch progress have been grouped above the machines instead of in front of the workers.

The blocky NPC art from the previous patch is retained. No advisor name, dialogue, business logic, database, polling or SQL changes. No changes to GameShell or the global stylesheet.

Commit the three files and wait for GitHub checks and Vercel deployment. Open HQ in the browser, check all five buttons, pause/resume motion, and verify layouts at each expansion level and on a narrow screen.

Static review only; browser/runtime checks remain to be performed.
