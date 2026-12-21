# Module 9 — Block-built employees and advisor close control

Apply after the previous Module 9 Advisor Visual Patch (Mira). No SQL, environment, dependency, cron or asset changes.

In GitHub, upload the contents of this ZIP at the repository root, keeping folder paths:
- Replace src/interior/draw.ts
- Replace src/business/AdvisorPanel.tsx
- Replace src/business/AdvisorPanel.css
- Replace src/business/BusinessPanel.tsx
- Add this guide (optional)

Keep the original advisor-character.webp and GameShell.tsx from the previous visual patch.

The toy-like staff are built from original isometric cuboids, with rectangular bodies/limbs, varied skin tones/hair, faces, department uniforms and production safety helmets. Mira's small in-scene NPC uses the same renderer and distinct clothing. No changes to the employee counts, placements, cap, simulation rules, canvas frame rate or requests. Existing motion toggle still controls rendering.

The advisor's floating middle-of-scene header is visually removed. An accessible close button is now integrated into Mira's nameplate beneath her illustrated portrait at the lower-left edge. The keyboard Escape action still closes the dialogue, the close action does not decline an offer, and other management panels keep their ordinary headers. Existing advisor automatic appearance and server action handling are unchanged.

After GitHub Actions and Vercel Ready, hard-refresh. Confirm visible faces/clothing, the advisor box closing/reopening while waiting and running, unchanged offer semantics, other drawer close buttons, and fullscreen/smaller display. Visual runtime validation is pending; sources and ZIP checked statically only.
