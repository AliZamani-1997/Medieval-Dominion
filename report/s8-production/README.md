# S8 — Production and living standards

**Date:** 2026-12-29 (part 1), 2026-12-30 (part 2)
**Status:** Completed — recipes/workshops, house condition and maintenance, housing score, personal needs, full daily routines and the near/distant equivalence gate are done
**Roadmap:** `docs/roadmap/New_Roadmap.md` S8 (Resource stage 2; Closed Economy phases E–G)

## Requested

Continue with S8 after S7: data-driven recipes (planks, firewood, flour, bread, bricks), workshops, furniture/house condition/living-standard tiers, personal needs, full daily routines, near/distant simulation; gate: visible and off-screen households give equivalent economic results.

## Done — Part 1 (recipes and workshops, 2026-12-29)

- **Data-driven workshop recipes** (`scripts/production/workshop_recipe.gd`, `resources/production/recipes/*.tres`):
  - `recipe_planks` — 2 wood → 1 planks, sawmill, 20 s
  - `recipe_firewood` — 1 wood → 2 firewood, splitter, 10 s
  - `recipe_flour` — 2 food → 1 flour, mill, 20 s
  - `recipe_bread` — 1 flour + 1 wood → 2 bread, bakery, 25 s
  - `recipe_bricks` — 2 clay + 1 wood → 2 bricks, brickworks, 30 s
- **Market goods** (`scripts/economy/market.gd`): prices for clay 1, planks 6, firewood 2, flour 4, bread 4, bricks 4 coins; yearly trader limits clay 60, planks 60, firewood 100, flour 60, bread 80, bricks 50; `trader_bought` tracks them and resets each year. Every recipe adds value at these prices.
- **Workshops** (`scripts/production/production_manager.gd`, `ProductionManager`):
  - Government buys raw inputs (food, wood, stone, clay) from the trader into the workshop store (`buy_input`, `buy_inputs_for(recipe)` buys only missing inputs for one run, `input_cost`).
  - `queue_order(recipe_id)` starts one order per workshop (sawmill, splitter, mill, bakery, brickworks); inputs are consumed once on start, a busy workshop or missing inputs refuse the order.
  - `advance(sim_delta)` progresses orders in simulation seconds (0 while paused); completion adds the exact outputs once and is idempotent; `production_records` keeps the last 200 runs.
  - `sell_output(good, amount)` sells stored goods to the trader within the yearly limit; revenue goes to the treasury through the ledger.
  - `invariant_violations()` (no negative store stock, busy workshop always points at a running order), `to_dict` / `from_dict` mid-order.
- **Near/distant equivalence** (`PopulationManager.process_season`): the representative-day ration is now allocated at the very start of the settlement (before production) when the day did not run, matching the day-run path (`begin_season` at day start). Day-run (visible) and settlement-only (off-screen) households therefore produce identical results. Wear of clothing/tools is snapped to 4 decimals so condition thresholds are deterministic across JSON save/load round-trips.
- **UI**: `scripts/ui/production_panel.gd` (`ProductionPanel`) with workshop store chips and one row per recipe (inputs → outputs, duration, workshop, progress %, Buy / Start / Sell buttons, tooltips, disabled states); fourth HUD tab (`Tab_workshop`, hotkey `P`); `main.gd` creates `ProductionManager`, advances it with simulation time, saves/loads it and toggles the panel exclusively with the other panels. `capture_screenshot.gd` gained a `workshop` flag.
- **Tests**: `tests/test_production.gd` (123 checks) registered in `tests/run_all.gd`; `tests/test_services.gd` satisfaction fixture now keeps ample food/wood so availability does not mask the modifier checks; `test_family` round-trip stays green thanks to the wear snapping.
- **Screenshot:** `screenshots/s8_workshops.png` (workshop panel open with planks at 75%, bricks at 50%, others idle).

## Done — Part 2 (house condition, housing score, personal needs, full daily routines, 2026-12-30)

- **House condition decay and maintenance** (`scripts/society/population_manager.gd`):
  - `_decay_house_conditions()`: every house loses 0.02 condition per season, ×1.5 in winter (0.03), +0.01 when overcrowded; `summary["house_condition_loss"]` sums the loss.
  - `repair_house(household)`: priority-3 household maintenance (Closed Living Economy §4.2, §9.3) — 1 wood + 5.00 coins (ledger reason `house_repair`) restore +0.15 condition, capped at 1.0; refused at full condition or without wood/coins; each repair is appended to `house_repair_records` (capped at 200) and counted in `summary["house_repairs"]`.
  - `_household_purchases()` repairs automatically when condition < 0.75, before tool purchases (priority 3 before 4) and comfort goods.
- **Housing score and living-standard tiers**:
  - `housing_score(household)` 0..100, separate from cash: condition 40, space/crowding 20 (−10 per resident over capacity), house level 20 (0/10/20 for L1/L2/L3), furniture 15 (proportional to the four comfort fixtures), storage 5 (chest).
  - `compute_living_standard()` now requires housing score ≥ 50 / 70 / 85 for tiers 3 / 4 / 5, so a wealthy household in a damaged or overcrowded house stays at a low tier (Closed Living Economy §23.5 scenario 11) and a worn house drops the tier until it is maintained.
- **Personal needs** (`scripts/society/person_needs.gd`, `PersonData` fields):
  - `hunger` (0 fed .. 100 starving), `fatigue` (0 rested .. 100 exhausted), `warmth` (0 freezing .. 100 warm), `health` (0..100), `social_need` (0 isolated .. 100 fulfilled), `personal_satisfaction` (0..100).
  - `_update_personal_needs()` runs once per season from the season's real conditions — the household's ration share, firewood, clothing worn during the season, house condition (after decay) — before household purchases, so a visible day and an off-screen day give identical values; personal satisfaction is refreshed again after purchases so newly bought clothing counts.
  - Targets: hunger moves halfway toward `(1 − food_share) × 100`; warmth loses 50 in winter without fuel (35 in autumn), 15 for no cloak in autumn/winter, 10 for no body clothing, up to 20 for a worn house; fatigue targets 25 (workers) / 10 (others) +15 hungry, +10 cold winter, +5 elders; health −0.10 per point of hunger above 50, −0.10 per point of warmth below 30, −0.05 per point of fatigue above 70, +4 recovery (+2 with a healer) when hunger < 25, warmth > 60 and fatigue < 50; social need targets 70 +15 with family at home +10 with a church +5 for children −15 living alone.
  - `PersonNeeds.work_factor()`: exactly 1.0 when needs are met; penalties only from hunger > 50 (up to −35%), fatigue > 60 (−15%), warmth < 20 (−20%) and health < 50 (−35%), floor 0.25; applied to job output in `process_season`.
  - `PersonNeeds.death_chance_modifier()`: +0.20 × (80 − health)/100 when health < 80 (no change at full health; age-65 chance 11% → 17% at health 50).
  - `PersonNeeds.satisfaction()`: 100 − 0.45·hunger − 0.15·fatigue − 0.30·(100 − warmth) − 0.35·(100 − health) − 0.15·(100 − social) − 8 when clothing is missing.
  - `village_quality_of_life()` / `summary["quality_of_life"]`: averages of hunger, fatigue, warmth, health, social need, personal satisfaction, household satisfaction, house condition, housing score, living standard plus population and household counts.
- **Full daily routines** (`scripts/simulation/daily_schedule.gd`, `WorkerVisualManager`):
  - Evening sub-slices inside the existing 140–160 s HOME phase (all legacy phase times unchanged): 140–146 evening meal (`EATING`), then workers `RESTING`; the household's shopper (lowest-id living adult without a job) `SHOPPING` at the market; devout non-workers (religiousness ≥ 70) `WORSHIP` at the church when it is open; other non-workers `HOUSEHOLD_TASK` until 153 s and `SOCIALIZING` after.
  - `activity_key()` distinguishes the HOME sub-slices so a running clock refreshes activities without re-serving meals; `_shopper_ids()` designates one shopper per household; `WorkerVisualManager` gained `market_spot_for()` / `church_spot_for()` targets and handles `SHOPPING`/`WORSHIP` movement.
- **UI** (`scripts/ui/society_panel.gd`): household house icon is tinted and tooltipped by house condition, the household name tooltip shows condition and housing score, each person row has a personal satisfaction mood stat and the name tooltip lists the five needs.
- **Save/load**: person needs fields, `house_condition`, `house_repair_records` and the schedule key state survive JSON round-trips with defaults for older saves.
- **Tests**: `tests/test_needs_housing.gd` (148 checks) registered in `tests/run_all.gd`.
- **Screenshots:** `screenshots/s8_society_needs.png` (society panel with condition-tinted house icons, living standards and personal satisfaction), `screenshots/s8_evening_routine.png` (evening at 150 s with the church open); `capture_screenshot.gd` gained the `evening` flag.

## Verification

- **All 16 suites pass** (`tests/run_all.gd`): **2150 checks, 0 failures** — foundations 47, founders_jobs 90, society 321, family 100, economy 90, military 421, ui 117, visuals 109, animals 69, weather 23, challenges 85, assets 254, services 44, household_depth 109, production 123, needs_housing 148.
- Recipe data: 5 resources load with the documented workshop, inputs, outputs and duration; all add value; prices and trader limits exist for clay and the five processed goods.
- Workshop flow: buying 4 wood costs 8 coins through the ledger; order start consumes exactly the inputs; paused (0 s) advances nothing; 10 s/20 s/30 s completions produce exactly 1 plank / 2 firewood / 2 bricks; a completed order never produces again; a busy workshop refuses a second order; selling 1 plank yields 6 coins to the treasury; the trader buys only its yearly brick limit (50) and the rest stays in the store; a second sale on the exhausted limit yields nothing.
- Save/load: store, running order progress and workshop occupancy survive a JSON round-trip; the loaded order completes once (2 bread) and never again.
- **S8 gate evidence:** a day-run village (ration allocated at day start, breakfast/midday/evening meals served every season) and an off-screen village (settlement only) are identical after 8 seasons (stock, coins, satisfaction, people); identical in a short-stock season (household with 5 food loses satisfaction in both); identical for a mixed village where the day runs everywhere. `food_eaten` and `wood_burned` match every season.
- Main scene headless clean; workshop panel screenshot inspected.
- Part 2: spring decay 0.02 / winter 0.03 / overcrowded +0.01; repair 0.70 → 0.85 for 1 wood + 5.00 coins with ledger reason `house_repair`, capped at 1.0, refused without wood or coins; automatic repair below 0.75 (0.70 − 0.02 + 0.15 = 0.83) and no repair at 0.90; housing score 60 fresh, 40 at half condition, 50 overcrowded, < 40 for a rich but damaged and overcrowded house; tiers 3/4/5 blocked at housing < 50/70/85 and restored after repair; well-fed baseline (hunger 0, warmth 99.8, health 100, work factor 1.0, fatigue 12.5 worker / 5 idle target, social 73.75, satisfaction formula) and quality-of-life averages; hunger 50 → 75 through short seasons, health erosion, hunger 80 cutting wood output by 21%, partial ration → hunger 25; winter without fuel/clothing warmth 62.2 vs 99.7 with fuel and clothes; autumn 82.3 with cloak vs 69.8 without; social 76.25 with church, 66.25 living alone; health −4 at hunger 90, +4 recovery (+6 with healer), −1.77 at warmth 12.3; age-65 death chance 11% → 17% at health 50; evening routine states at 5/25/50/90/120/142/150/156/170 s, shopper/worship/chores/socialising/child, no double meal, no shopper in a worker-only household; visual targets at the market and church; save/load of needs, condition, repair records and next-season equality; visible vs off-screen needs, houses, satisfaction and repair records identical over 6 seasons incl. a shortage season; same seed → same needs; society panel housing/needs display. Main scene and main menu headless clean; both screenshots inspected.

## Not verified

- Balance of recipe inputs/outputs, durations, prices and trader limits (starting values; no human playtest).
- Balance of the S8 part 2 values (decay 0.02/0.03, repair 1 wood + 5.00 coins for +0.15, housing weights and 50/70/85 thresholds, need rates and penalties, health recovery) is untested by a human.

## Docs touched

- `docs/PROGRESS.md` updated (owner-approved file). No other file in `docs/` was changed.

## Open items / Next steps

- S5 evidence: extend the family long-run gate to 200 seasons; S4 buyer order (other families, then government, then trader).
- S10 industry chains (iron/copper smelting, leather, textiles); S13 terrain/benchmark scenes; S14 tutorial/export builds.
- Owner playtest of S6–S8 balance (services, meals, spoilage, recipes, housing maintenance, needs).
