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

## Module 5 candidate economy formulas (not yet balance-approved)
Existing Module 1 product, price, demand, level, starting-resource and duration values are unchanged. The previously proposed salary and overhead values are adopted for testing. Exact tuning decisions below require organizer review and final balancing before event day; they are not new player-facing complexity.

- Each 30-second tick: finish due upgrades; transfer prepaid completed batches to inventory; automatic sales; monthly bills and arrears payment; start affordable new batches; update efficiency/satisfaction. First manufacturing starts on first due tick after line activation. No new batch if it cannot complete by tick 180. Stop/switch affects future batches only.
- Workforce: production can run floor(2 × production employees / 5) lines (minimum one if production staff >0), capped by company lines. Existing in-flight batches finish even if staffing falls. Sales demand uses base product demand × pricing multiplier × completed research multiplier × active marketing multiplier × max(1, sales employees × sales workstation multiplier / 3). Fulfillment is capped by stock and by effective staffing below 3. Sales workstation adds 20% reach per upgrade level. All units round down, with potential demand minimum one for listed products. No sales with zero sales staff. Product is listed when stocked or selected by enabled line; no demand for inactive products with zero stock.
- Machinery and production workstation each add 20% nominal batch capacity per extra level, additive, then product-specific production automation research multiplies batch by 1.2. Batch duration unchanged. Cost research reduces unit cost by 10%; product innovation increases demand by 10%. Marketing increases demand by 25% while active (max of overlapping effects). Partial batches permitted if cash, target or warehouse restrict full batch; integer rounding down. Target is shared stock plus in-progress units for that product, warehouse counts all stock plus in-progress units. Lines are evaluated in ascending number for deterministic contention.
- Cash-paid manufacturing creates WIP/inventory asset (not immediate profit expense). Sales recognize revenue and proportional weighted-average inventory cost (all remaining basis on final unit). Bills each 5 minutes: ₹2,500 per employee plus ₹20k/35k/50k base overhead, operations workstation reduces overhead 5% per extra level. Full bill accrues profit expense; unpaid amount is debt/arrears, later cash repayment is not another expense. No further manufacturing while arrears remain. No free income or expenses lost. No new loan handling in this module.
- Satisfaction starts 70. Each simulated month uses fulfilled demand ratio: +3 if >=90%, +1 if >=70%, -1 if >=40%, else -3; no listed demand = -2. Effective operations staffing >=3 softens a negative service month by one point (not idle months); operations workstation boosts staff effectiveness 20% per extra level. Clamp 0–100.
- Efficiency uses running average over all processed ticks, half machine utilization (in-flight lines / installed line count) and half fulfilled demand (units sold / demand). Idle component = 0 when denominator demand is zero. Stored as basis points 0–10000; display percent. Metrics and economics to tune during rehearsal.
- No manual game controls, NPC offers, emergency loan issuance, market effects, final scoring, city or game art in Module 5. Those remain in their approved modules. No live competition start until actions are installed and the organizer is ready.

## Module 6 candidate business-action rules (review before final balance)
The approved products, initial capital, company levels, loan limit and clock remain unchanged. These candidate rules are introduced for testing, not silent final approvals:
- Hire one employee at a time in the interface, ₹5,000 per hire expensed immediately; server accepts integer quantity within total employee limit (14/22/30). Free reassignment between the three departments, no dismissals. Salary ₹2,500 per employee/month as in Module 5.
- Machine upgrade to L2/L3 costs ₹50,000/₹1,00,000; workstation to L2/L3 ₹40,000/₹80,000. Equipment upgrade construction nominal 60/90 seconds (rounded up to the next economic tick). Equipment can reach L3 at any company level. A machine in upgrade will finish its existing batch but cannot start another until completion. Workstation and company upgrades apply effects at completion. No same-target duplicate pending upgrades.
- Company L2/L3 costs and nominal durations remain ₹2.5L/180s and ₹5L/300s, rounded up to tick. No upgrades that cannot finish before competition ends. Factory and workstations bought as capital assets; cash falls but purchase is not an immediate profit expense. Module 13 must add explicit capital valuation policy (including pending cost if relevant) and subtract liabilities. No arbitrary resale/refunds.
- Set line target between 1 and current warehouse capacity; stock plus in-flight units across all lines is counted by existing engine. Changing product/target or stopping a line never destroys prepaid WIP. Pricing changes affect future sales only. Locked products cannot be configured or priced. Upgrades and hires blocked while bills remain unpaid; transfers, pricing, stop/start settings remain allowed while running.
- Emergency loan: ₹2L only if cash strictly below ₹1L, once per company even after repayment, no new loan in final 300 seconds. ₹2.2L outstanding at issue, ₹20k finance charge booked as profit expense once, principal not revenue. Full repayment only when affordable and no operating arrears; no extra expense when repaid. Module 13 must subtract remaining loan balance from net worth. Loan rules are virtual gameplay, not real-world financial guidance.
- Manual actions only during running status, not waiting, paused, market decision or finished. NPC/market actions are separate later modules.
- Temporary admin controls only on explicitly marked Module 6 rehearsal, with active Cron required to start/resume. Final official controls are deferred to Module 12. SQL-only privileged archive of development rehearsal is not normal competition reset. Official reset still requires published results.

## Module 7 city implementation
Fictional technology district: 14 anonymous office buildings, park, roads and local traffic; one highlighted own HQ with distinct completed level 1/2/3 exterior. All teams see the same scenery; no opponent mapping, score or level inference. Pan/zoom and enter company are local navigation only, do not spend or advance time. Actual building entry currently routes to Module 6 dashboard; interactive department interiors are Module 8. The business rules above are unchanged.


## Module 8
Module 8 adds clickable production, sales, operations and warehouse rooms, fixed isometric cutaway interior; HUD inside both city and company view. Footer opens production, product price, workforce, workstation and finance/expansion/loan panels. Machines reflect installed lines and completed machine level; department equipment reflects workstation level; representative avatars/crates reflect snapshot counts. Actual batch progress derived from due tick and rounded duration, not animation. No gameplay values, rules or actions changed.


## Module 8 fullscreen revision
Module 8 visual revision: registered participant game fills available browser screen; optional native fullscreen, accessible account menu and larger controls. Original rules, actions, anonymous city and server authority unchanged.


## Module 9 implementation
- Advisor inside the HQ plus persistent in-game shortcut; optional offers, no forced panel or employee cost. Server chooses one shared 30-second-aligned random interval (360–480 seconds), marketing/research (equal chance), research subtype (equal chance) and randomized full product order. Each registered company receives the first unlocked eligible product; completed research type/product combinations excluded. One offer maximum, 120 simulation seconds, decline or ignore free. No offer with less than 120 seconds remaining. No new offers during market decisions or historical catch-up; next interval measured from dispatch. Existing offers use normal simulation-time expiry, frozen on admin pause; market actions blocked. Review pending-offer timing when implementing Module 10.
- Marketing begins on next 30-second economic tick and lasts 8 ticks (240 simulated seconds); no guarantee of sales. Research activates immediately for future eligible engine operations; no retroactive effect on prepaid batches. Both charged once to cash and expense; insufficient cash or unpaid operating bills block acceptance. Existing engine applies the approved multipliers.

## Module 10 candidate market engine and balancing
- Fifteen fictional, non-repeating district-wide market templates, administrator chooses any unused template in rehearsals; official controls remain deferred to Module 12. Suggested 10–15 events during the 90-minute session, spaced several minutes apart. Three visible choices per situation, common 60 active-second deadline, immutable first submitted choice. No early closure or manual selection of outcomes.
- Option 1: a paid response (₹14k–₹30k), generally +3 to +5 satisfaction points. Option 2: a conditional response depending on actual staff, level, satisfaction, efficiency, finished inventory, completed research or workstation level, with scenario-specific grant ₹12k–₹25k or free operational mitigation, and +1 to +3 satisfaction. Option 3: cash-neutral status quo, with scenario-specific satisfaction change (0 to −3). Option 3 also applies to no decision, unmet requirements, or unaffordable paid response (including arrears). Scenario text states thresholds and amounts; effects resolve server-side at the shared deadline after strictly earlier ticks, before any deadline-boundary tick. Income/expense booked into profit and cash through existing ledger; satisfaction clamped to 0–100. No direct change to base product demand, batch capacity, unlocked products, or efficiency formula. These exact scenario numbers are candidate game balance values, not previously approved final values. Validate in rehearsals.
- Manual actions and advisor acceptance remain locked; scheduled manufacturing, sales, upgrades and bills continue. New advisor dispatch deferred; existing active offers get 60 extra simulation seconds capped at 5400 to restore time lost. Admin pause freezes the window, resume restores event state. No launches when less than 60 game seconds remain.
- Existing Cron settles on first processing pass after deadline (normally within 30 seconds plus catch-up/poll delay). Decisions rejected at exact authoritative deadline even if settlement not happened. No early settlement if everyone answers. No new tables or Cron job. Browser approximates countdown from server snapshot, polls every four seconds while active, displays only own outcome. Module 11 will address synchronization and performance further.
