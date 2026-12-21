# TECH TYCOON — approved gameplay baseline (Module 1 v4.1)
Gyan Mitra, 19 February 2027. Preliminary business MCQ handled by organizers; main simulation is 90 real minutes, 15 team companies and 1 admin.

## Locked gameplay
- Each company starts with ₹10 lakh virtual cash and 10 employees: production 5, sales 3, operations 2.
- Idle automatic production and sales with manual line start/stop/switch and inventory target. Budget, standard, premium pricing: price 90/100/115% and demand 130/100/70%.
- Three company levels and interactive machinery/workstation upgrades. Unlock earbuds/smartwatches/smartphones initially, tablet at L2 and laptop at L3.
- Product-specific optional NPC opportunity: one unlocked product at a time, either marketing or research. Equivalent randomized schedule/types/product order across teams with first eligible unlocked product. Exclude completed research. Every 6–8 simulation minutes; 2-minute acceptance window; max one open offer; skip/decline no penalty; defer during market window. Marketing +25% demand for 4 min. Research once per product and type: manufacturing cost -10%, demand +10%, or batch +20%.
- 15 predefined market situations, usually 10–15 triggered by administrator, one at a time, three options, common 60-second deadline; default if unanswered; no overlapping situations. Manual business actions blocked while normal scheduled operations continue. Outcomes private, server-controlled, depend on company and choice.
- Emergency borrowing once, ₹2 lakh when cash below ₹1 lakh; repayment obligation ₹2.2 lakh; no new loan in final five minutes.
- 30-second economic tick, 5-minute simulated month, 180 ticks / 18 months. Pause freezes all elapsed simulation timing. Reconnect recovers authoritative state. No client-dependent business processing.
- City/interior graphics, local NPC movement, animation and sound only in browser. Other buildings visually anonymous and unchanged. Never expose competitors' private company data or rankings before explicit final results publication.
- Automatic final evaluation: net worth 50%, profit 25%, satisfaction 15%, efficiency 10%. Top three; admin CSV and explicit publish.

## Initial numerical baseline (subject to balancing)
Money is integer paise in the database, INR display only.

| Product | Level | Cost ₹ | Price ₹ | Batch | Seconds | Demand/tick | Marketing ₹ | Research ₹ |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Earbuds | 1 | 600 | 1000 | 60 | 30 | 30 | 10000 | 35000 |
| Smartwatch | 1 | 1400 | 2200 | 30 | 60 | 15 | 15000 | 45000 |
| Smartphone | 1 | 6000 | 9000 | 10 | 60 | 5 | 20000 | 60000 |
| Tablet | 2 | 9000 | 13500 | 6 | 90 | 3 | 25000 | 80000 |
| Laptop | 3 | 18000 | 26000 | 4 | 90 | 2 | 30000 | 100000 |

| Level | Employee cap | Lines | Warehouse units | Upgrade ₹ | Seconds |
|---|---:|---:|---:|---:|---:|---:|
| Startup 1 | 14 | 2 | 300 | 0 | 0 |
| Enterprise 2 | 22 | 3 | 600 | 250000 | 180 |
| Corporation 3 | 30 | 4 | 1000 | 500000 | 300 |

Starting satisfaction 70. Provisional prior figures: salary ₹2500/employee/month, hiring ₹5000, operating cost ₹20k/35k/50k per simulated month. Final cost and upgrade formulas, affordability, loan repayment accounting, valuation/normalization, event effects, exact satisfaction/efficiency and tie-breaks require balancing and approval in the appropriate modules. No financial rules may be silently changed. Seed tables mirror Module 2 frontend reference numbers; future backend is authoritative. Keep configuration fixed during an active competition.

## Approved account and competition reset revision
15 fixed team usernames team01–team15 and one admin. Organizer issues unique passwords, no public signup or user-created credentials. Teams provide only their company name on each new session, once while waiting (unique, 2–40 characters). Admin starts only when all 15 are named. Admin-controlled reset after results are explicitly published, not automatic timed reset: preserve archived results, create fresh unnamed company state with retained user accounts and slots, wait again for registration. No deletion of historic results or companies; no automatic start.
