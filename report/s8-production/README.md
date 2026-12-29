# S8 — Production and living standards (part 1)

**Date:** 2026-12-29
**Status:** Partially completed — recipes/workshops and the near/distant equivalence gate are done; personal needs, full daily routines and house condition maintenance remain
**Roadmap:** `docs/roadmap/New_Roadmap.md` S8 (Resource stage 2; Closed Economy phases E–G)

## Requested

Continue with S8 after S7: data-driven recipes (planks, firewood, flour, bread, bricks), workshops, furniture/house condition/living-standard tiers, personal needs, full daily routines, near/distant simulation; gate: visible and off-screen households give equivalent economic results.

## Done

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

## Verification

- **All 15 suites pass** (`tests/run_all.gd`): **2002 checks, 0 failures** — foundations 47, founders_jobs 90, society 321, family 100, economy 90, military 421, ui 117, visuals 109, animals 69, weather 23, challenges 85, assets 254, services 44, household_depth 109, production 123.
- Recipe data: 5 resources load with the documented workshop, inputs, outputs and duration; all add value; prices and trader limits exist for clay and the five processed goods.
- Workshop flow: buying 4 wood costs 8 coins through the ledger; order start consumes exactly the inputs; paused (0 s) advances nothing; 10 s/20 s/30 s completions produce exactly 1 plank / 2 firewood / 2 bricks; a completed order never produces again; a busy workshop refuses a second order; selling 1 plank yields 6 coins to the treasury; the trader buys only its yearly brick limit (50) and the rest stays in the store; a second sale on the exhausted limit yields nothing.
- Save/load: store, running order progress and workshop occupancy survive a JSON round-trip; the loaded order completes once (2 bread) and never again.
- **S8 gate evidence:** a day-run village (ration allocated at day start, breakfast/midday/evening meals served every season) and an off-screen village (settlement only) are identical after 8 seasons (stock, coins, satisfaction, people); identical in a short-stock season (household with 5 food loses satisfaction in both); identical for a mixed village where the day runs everywhere. `food_eaten` and `wood_burned` match every season.
- Main scene headless clean; workshop panel screenshot inspected.

## Not verified

- Balance of recipe inputs/outputs, durations, prices and trader limits (starting values; no human playtest).
- S8 checklist items still open: **personal needs** (hunger/fatigue/warmth/health per person), **full daily routines** (shopping, worship, socialising, household tasks beyond the current day phases), **house condition** (decay/maintenance logic; still a stored field), and the richer living-standard/housing score.

## Docs touched

- `docs/PROGRESS.md` updated (owner-approved file). No other file in `docs/` was changed.

## Open items / Next steps

- S8 part 2: personal needs and conditions per person, house condition decay/repair, remaining daily routine activities, housing score in the living standard.
- S5 evidence: extend the family long-run gate to 200 seasons; S4 buyer order (other families, then government, then trader).
