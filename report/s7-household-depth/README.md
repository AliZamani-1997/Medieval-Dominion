# S7 — Household depth

**Date:** 2026-12-29
**Status:** Completed — the 14 Closed Living Economy §23.5 scenarios pass in `tests/test_household_depth.gd`
**Roadmap:** `docs/roadmap/New_Roadmap.md` S7 (Closed Economy phases B–D)

## Requested

Close the S7 gap found in the S0 audit: household budget, reserves and purchase decisions plus clothing/tools wear, repair and missing-tool effects already existed; **personal inventory and the representative-day ration** were missing, and the §23.5 gate scenarios (daily meals, packed food, spoilage, workshop sale to a household) were not all implemented.

## Done

- **Representative-day food cycle** (`scripts/society/population_manager.gd`, `scripts/society/person_data.gd`, `scripts/main.gd`):
  - `begin_season(season_name, year)` — start of the representative day: the season's food ration (10 per adult, 5 per child) leaves household stock **once**, allocated per person (`daily_ration`); workers (including 14–17 apprentices) carry 30% as `packed_food` for the midday meal. Short stock gives a proportional partial ration. Idempotent per day label.
  - `set_schedule_time()` — meal phases serve the ration: `BREAKFAST` 40% at home, `MIDDAY_MEAL` 30% (workers eat their packed food), `HOME` 30% evening meal at home; tracks `meals_eaten`; never touches household stock or money.
  - `process_season()` step 2 — if the day already ran (`begin_season` called) it only finishes uneaten rations and counts the allocation once; if the day never ran (headless settlement path) it allocates and consumes at settlement. **The ration is never charged twice.**
  - `main.gd` calls `begin_season()` for the first day in `_ready()` and for the new season after each settlement in `_on_season_changed()`; save/load restores `day_label`, `day_food`, per-person `daily_ration`, `meals_eaten`, `packed_food`, so loading mid-day never re-allocates or re-eats.
- **Spoilage** (Closed Living Economy §6.6, §23.5 scenario 9): stored food above `food_storage_capacity()` spoils by 10% at season end after sales; loss is recorded in `spoilage_records` (`season`, `household_id`, `good`, `amount`, capped at 200) and reported in `summary["food_spoiled"]`. Capacity = 60 + 30 per house level above 1 + 20 with a `furniture_chest`.
- **Workshop → household sale** (`scripts/military/equipment/equipment_manager.gd`): `sell_instance_to_household(instance_id, household_id)` — the government sells a stored workshop item to a household at its market value (household → treasury internal transfer, ledger reason `equipment_sale`); the same instance changes owner (no new item), refuses non-government / not-in-store / unaffordable items.
- **Tests:** `tests/test_household_depth.gd` (109 checks) covering all 14 scenarios plus partial-ration shortage, mid-day packed-food save/load and storage capacity; registered in `tests/run_all.gd`.
- **Screenshot:** `screenshots/s7_day.png` (main scene after a simulated year with the day cycle, no errors).

## Verification

- **All 13 suites pass** (`tests/run_all.gd`): **1783 checks, 0 failures** — foundations 47, society 315, family 100, economy 90, military 421, ui 117, visuals 109, animals 69, weather 23, challenges 85, assets 254, services 44, household_depth 109.
- Scenario results: ration leaves stock once at day start (20 for two adults); meals 4 / 7 / 10 eaten; settlement counts 80 for eight adults and leaves stock unchanged; packed food 3.0 carried, kept through save/load, eaten at midday; tunic bought for 500 hundredths (price from item data) with stock −1 and village + trader coins constant; one garment has one wearer; axe condition drops, stays household-owned, one axe per worker; club job consumes 2 wood, completes, sells to household 1 for 200 (internal, same instance, invariant check clean); no purchase without coins or stock; exhausted trader limits leave surplus unsold; 300 food → 280 after the ration, 200 sold, 20 excess over 60 capacity → 2.0 spoiled and recorded, a chest removes the spoilage; winter without wood: −15 target satisfaction (66.25 vs 70.0) and 5 wood bought afterwards; 500 coins alone leave a bare level 1 house at tier 1, everything but a bigger house caps at tier 4; internal trade keeps village + trader constant; save/load preserves balances, items, ownership/custody and mid-day ration; three seasons consume 240 for eight adults (no double charge); half larder gives 5 per adult and a 30-point satisfaction penalty.
- Main scene headless run clean; screenshot `s7_day.png` inspected.

## Not verified

- Owner playtest of S6/S7 combined (the first-playable gate); balance of the spoilage rate (10%), storage capacity (60/+30/+20) and meal shares (40/30/30) is untested by a human.
- Long-run balance with spoilage: the 110-season family test still passes its invariants (population, inheritance), but its growth figures may differ slightly from before.

## Docs touched

- `docs/PROGRESS.md` updated (owner-approved file). No other file in `docs/` was changed.

## Open items / Next steps

- S8 — Production and living standards: data-driven recipes (planks, firewood, flour, bread, bricks), workshops, house condition, personal needs, near/distant people simulation.
- S5 evidence: extend the family long-run gate to 200 seasons.
- Consider showing today's packed food / spoilage in the society panel toast if the owner wants more visibility.
