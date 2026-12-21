# Module 9 — Mira visual advisor patch

Requires the deployed Module 9 and existing schema 7. No SQL migrations, dependency changes or Cron changes.

## GitHub upload
Extract this ZIP, open the Tech Tycoon repository on GitHub, and upload the contents at the repository root preserving all paths.
- Replace src/business/AdvisorPanel.tsx
- Replace src/business/BusinessPanel.tsx
- Replace src/interior/GameShell.tsx
- Add src/business/AdvisorPanel.css
- Add src/business/advisor-character.webp
- Add this guide (optional)

Do not delete other files. Commit and wait for GitHub Actions and Vercel. Hard refresh the site.

## Expected behavior
- Click the advisor marker or top-right Advisor button while waiting: original illustrated business advisor Mira and a compact speech panel at the lower left. The rest of the game remains visible.
- In the city, opening the advisor preserves the current map instead of jumping to the interior.
- New pending offers open the dialogue once per offer during running state when no other management panel is open. If a production/sales/other drawer is open, the advisor waits until it closes. Dismissing the dialogue does not decline the offer; the existing highlighted shortcut remains.
- Accept/decline still go through exactly the same Module 9 command path, including UUID retries and server gating. Offers are never automatically accepted.
- The friendly, excited or concerned pose depends on the confirmed offer, status, campaign/research history, affordability and connectivity. Confirmed commands still use existing feedback.
- Campaign/research records are accessible under the expandable section in the dialogue. The small isometric NPC remains unchanged.
- Pose artwork is a local compressed WebP sprite file; no third-party image service nor extra polling. A short entrance animation honors reduced-motion and the existing motion toggle.

## Check after deployment
1. CI passes (existing tests/typecheck/build). Vercel Ready.
2. Waiting state: portrait visible, no offer or active action. Close and reopen. City/HQ navigation still works.
3. Optional controlled M9 rehearsal: first offer usually appears after 6–8 active minutes plus tick/refresh delay. Confirm auto-open, accept or decline, close/reopen without repeat dispatch, expiry, research/campaign record and disabled actions during pause.
4. Check desktop and a narrower viewport, and fullscreen. If an offer arrives while managing another section, verify that the other controls stay open and Mira appears after closing them.
5. On finishing a rehearsal follow the original Module 9 guide (pause/finish, deactivate Cron, archive if desired).
No SQL test needs rerunning for this visual-only change. Runtime verification has not been performed; source and ZIP static review only.
