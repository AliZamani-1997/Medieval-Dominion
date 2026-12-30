# Medieval Dominion — Progress

Live status for `docs/roadmap/New_Roadmap.md` (S0–S14). Read this at the start of every session and keep it current: stage, finished tasks, open problems, decisions taken. Full evidence lives in `report/<task-name>/`.

## Current stage

**S9 — Animals: done (gate confirmed and gaps closed 2026-12-30).**
Done: groups (herds/packs), behavior state machine on a decision interval, species-profile threat responses, threat events for livestock and workers resolved once, predation pressure, hunting yields preview and group updates, taming eligibility, pen capacity, ownership transfer, caretakers, feeding, controlled breeding, animal work (plow cow +10% farm output), invariants, schema version, animal panel + HUD tab (A).
S0, S1, S2, S3, S6, S7, S8, S9 done; S4, S5, S10, S11, S12 partly or fully existed from M01–M05 (S4 buyer order open; S5 gate test runs 110 of the asked 200 seasons; S10/S11 gates partly covered by `test_military.gd`).
Next candidates: S5 200-season gate evidence, S4 buyer order (other families → government → trader), S10 industry chains (iron/copper, leather, textiles), S11 gate confirmation, S12 checklist, S13 terrain/benchmarks, S14 tutorial/export.

## Finished stages and tasks

- **S0 — Audit and baseline (done, owner-approved 2026-12-29)** — report `report/s0-audit/README.md`.
  - Inventory, toolchain, headless runner `tests/run_all.gd`, baseline main scene 18.34–18.79 ms (53–54.5 FPS), 1351–1354 draw calls, ~678.8k primitives, 92.4 MB static memory on GTX 950M; S1–S14 comparison with conflicts.
- **S1 — Asset pipeline slice (done, owner approved by moving on 2026-12-29)** — report `report/s1-asset-pipeline/README.md`.
  - Materials collapsed to 10 per building, `_LOD1.glb` proxies (25% triangles, 4 materials), 18 curated buildings replaced, 186 shared materials rebuilt; `StageBuilder.spawn_model` adds collision box, `NavigationObstacle3D` and 80 m LOD1 switching; 30-building profile draw calls 1391 → 658 (view 75), 914 → 436 (view 34); `tests/test_assets.gd` (254 checks).
- **S2 — Foundations gate confirmed (2026-12-29)** — report `report/s2-foundations/README.md`.
  - Central `EventBus` (`scripts/core/event_bus.gd`, shared instance, no autoload) wired to treasury, society and challenge events; `SaveManager.migrate()` hook (schema v1); `tests/test_foundations.gd` (47 checks: clock, IDs, seeded RNG, ledger conservation, save → load → save identical).
- **S3 — Founders and jobs gate confirmed (2026-12-29)** — report `report/s3-founders-jobs/README.md`.
  - Delivered earlier by M01/M08; confirmed with `tests/test_founders_jobs.gd` (90 checks): coin accounts (no single Gold), 8 founders over 30 seeds (ages 18–25, born-with 20–80 + male +5 strength, literacy 0–40, knowledge 10–40, religiousness 0–100), Worker bodies linked to `person_id` with walk speed `1.7 × (0.8 + Speed/250)`, five JobDefinition resources, star-rated assignment panel, and the gate flow in the main scene: assign all eight through the panel → walk → work with job clips → season → save → change → load restores assignments, skill and bodies. No production code changes needed.
- **S6 — Services, learning, goals (done, owner moved on to S7 2026-12-29)** — report `report/s6-services/README.md`.
  - Services school 150.00 / church 120.00 / healer 100.00 through `open_service()`; school/home literacy, work knowledge, apprentice ×2 skill, church religiousness drift; goals 20 then 50; society panel services row (65 icons); `tests/test_services.gd` (44 checks).
- **S7 — Household depth (done 2026-12-29)** — report `report/s7-household-depth/README.md`.
  - Representative day: `begin_season()` takes the season's food ration out of household stock once and allocates it per person (workers pack 30% as `packed_food`); meal phases (breakfast 40%, midday 30%, evening 30%) eat it during the day; `process_season()` only finishes uneaten rations, so food is never charged twice; partial rations on shortage; save/load keeps mid-day state.
  - Spoilage: food above `food_storage_capacity()` (60 + 30 per house level above 1 + 20 with a chest) spoils 10% at season end, recorded in `spoilage_records` and `summary["food_spoiled"]`.
  - `EquipmentManager.sell_instance_to_household()` sells stored government workshop items to households (internal transfer, same instance, ledger `equipment_sale`).
  - `tests/test_household_depth.gd` (109 checks, the 14 §23.5 scenarios plus partial ration, packed-food save mid-day, storage capacity); screenshot `screenshots/s7_day.png`.
- **S9 — Animals (done 2026-12-30)** — report `report/s9-animals/README.md`.
  - Species resources (`resources/animals/*.tres`): threat profile (`fear_threshold`, `detection_range`, `defend_threshold`, `can_defend`), `feed_per_season` (cow 2, sheep 1, chicken 0.5), `work_role`/`work_bonus` (cow plow +10%), `supported_states()` derived from category/flags.
  - `AnimalManager`: `groups` (herd/pack with leader, target, membership on spawn/birth/promote, re-election and dissolution on hunt/death/demote), behavior state machine on a 1 s decision interval with a separate visual rng, `respond_to_threat()` (flee/defend/attack by profile), `_create_threat`/`resolve_threat` (livestock hurt/killed or worker injured once, severity minor/moderate/major, `resolved` flag), `predation_pressure()` (×1.15 background prey mortality with adult carnivores), `hunting_yields()` preview (species × condition × age factor 0.4/0.7/1.0), taming eligibility (age/health/condition), `pen_capacity()` (8 + 2 per house level above 1), `transfer_ownership()` (recorded), `assign_caretaker()` (custody separate from ownership), feeding from owner household stock with `feed_records`/`summary["animal_feed"]`, `set_breeding_allowed()`, `assign_work()`/`clear_work()`/`work_bonus()`, `invariant_violations()` (§25), schema version 1, new state in save/load (old saves rebuild groups).
  - Society/UI: `PopulationManager.attach_animals()` adds the work-animal bonus to job output; `AnimalPanel` (species count chips, per-animal rows with Hunt/Tame/Domesticate/Work/Caretaker, inline message), HUD 5th tab `Tab_pack` (hotkey `A`), main wiring; `tests/test_animals.gd` (70 checks, feeding accounted) and `tests/test_s9_animals_gate.gd` (160 checks); screenshot `screenshots/s9_animals.png`.
- **S8 — Production and living standards (done 2026-12-30)** — report `report/s8-production/README.md`.
  - `scripts/production/`: `WorkshopRecipe` + five recipe resources (planks 2 wood→1; firewood 1 wood→2; flour 2 food→1; bread 1 flour+1 wood→2; bricks 2 clay+1 wood→2) and `ProductionManager` (buy raw inputs from trader, one order per workshop, inputs consumed once on start, outputs once on completion, simulation-time progress, trader-limited sales, records, invariants, save/load).
  - `Market`: clay + processed goods prices (1/6/2/4/4/4) and yearly trader limits (60/60/100/60/80/50).
  - Near/distant equivalence: the ration is allocated at the start of `process_season` before production when the day did not run, so day-run and off-screen households match exactly; wear snapped to 4 decimals for JSON determinism.
  - UI: `ProductionPanel` + fourth HUD tab `Tab_workshop` + hotkey `P`; `main.gd` wires `ProductionManager` (advance, save/load, exclusive panels).
  - `tests/test_production.gd` (123 checks) incl. the S8 gate (identical state after 8 seasons, short-stock season, mixed village); screenshot `screenshots/s8_workshops.png`.
  - **Part 2 (2026-12-30):** house condition decays 0.02/season (×1.5 in winter, +0.01 overcrowded); `repair_house()` / priority-3 maintenance costs 1 wood + 5.00 coins for +0.15 condition (ledger `house_repair`, recorded in `house_repair_records`, `summary["house_repairs"]`); `housing_score()` (condition 40, space 20, level 20, fixtures 15, storage 5) gates tiers 3/4/5 at 50/70/85; personal needs on `PersonData` (`hunger`, `fatigue`, `warmth`, `health`, `social_need`, `personal_satisfaction`) with `PersonNeeds` (`work_factor` exactly 1.0 when met, `satisfaction`, `death_chance_modifier`), updated once per season from ration share/fuel/clothing/house condition before purchases; `village_quality_of_life()` and `summary["quality_of_life"]`; evening routine sub-slices in the HOME phase (evening meal, worker rest, household shopper at the market, devout non-worker worship at the church, chores then socialising) with market/church visual targets; society panel house-condition tint/tooltips and personal satisfaction stat; `tests/test_needs_housing.gd` (148 checks); screenshots `screenshots/s8_society_needs.png`, `screenshots/s8_evening_routine.png`.

## Earlier milestones (own roadmap M00–M08, complete)

M00 foundation, M01 society, M02 family/inheritance/loans/save-load, M03 living economy, M04 military, M07 interface, M08 living village, M05 world simulation, M06 graphics — commits `b4abd49` … `4fbaa5a`; reports `report/m04-military/` … `report/m08-living-village/`. These map onto New_Roadmap stages S0–S14 as listed in `report/s0-audit/README.md`.

## Open problems

- **S4:** Society §6 buyer order (other families, then government, then trader) is not implemented; households sell and buy only through the trader.
- **S5:** gate test runs 110 seasons, roadmap asks 200.
- **S6/S7 balance:** service costs, learning rates, meal shares (40/30/30), spoilage rate (10%) and storage capacity are untested by a human; owner playtest still welcome.
- **S8 balance:** recipe inputs/outputs/durations, prices (clay 1, planks 6, firewood 2, flour 4, bread 4, bricks 4), trader limits, house decay 0.02/0.03 and repair 1 wood + 5.00 coins for +0.15, housing score weights and 50/70/85 tier thresholds, need rates/penalties and health recovery are untested by a human.
- **S9 (remaining gaps):** no enclosures/buildings (pen capacity is a household rule only), no draft equipment/carts, no animal work beyond plowing, no seasonal grazing/world geography queries (wild animals feed abstractly), no LOD/multi-mesh animal rendering beyond distance-throttled visuals, no save migration entries beyond defaulted fields.
- **S9 balance:** threat chances, damage/injury ranges, feed costs, pen capacity, plow bonus and taming thresholds are untested by a human.
- **S10:** no iron/copper smelting, leather or textile chains (equipment recipes consume bought materials directly).
- **S13:** no terrain mesh, procedural regional maps, day cycle, water animation or attachable equipment; the seven Graphics §17 benchmark scenes are not built; navigation region bake still to come when pathfinding is designed.
- **S14:** no tutorial, balance passes, save migration entries (hook exists), or export builds.
- Save fidelity detail: free-form history records (`military` history payloads, `animals.season_products`, `challenges.event_history`) return ints as floats and `StringName` ids as strings after the first JSON load; values compare equal and the second save/load cycle is byte-identical.
- Docs drift (owner approval needed to edit `docs/`): Design Decisions §3 material table (16–22 / 34–39 / 35–41) is stale against measured 10 / 10 / 10; old `Roadmap.md` M03/M06 status lines are out of date.

## Decisions taken

- 2026-12-30 — S9: herds/packs join up to `group_size` members of one species (solitary species stay alone); behavior decisions run every 1 s of simulation time with a separate visual rng; threat states persist until the season boundary.
- 2026-12-30 — S9: threat response uses `fear_threshold` / `defend_threshold` / `can_defend` / `aggression` (flee, defend, attack); threats resolve once (`resolved` flag) as livestock damage (12 + 20×aggression + 0–8, kill at health 0) or worker injury (4 + 10×aggression + 0–3, applied to `PersonData.health`); severity minor ≤1 adult, moderate 2–3, major ≥4; kind stays "predator" with `target_kind` livestock/workers/village.
- 2026-12-30 — S9: adult domestic animals eat `feed_per_season` food from the owner household (fed −20 hunger, unfed +15); pen capacity 8 + 2 per house level above 1; taming needs age ≥ half maturity, health ≥ 40% base, condition ≥ 0.4; plow cow gives +10% farmer output; ownership transfers are recorded and custody (caretaker) is a separate field.
- 2026-12-30 — S8 part 2: house decay 0.02/season (winter ×1.5, +0.01 overcrowded); repair 1 wood + 5.00 coins → +0.15 condition (threshold 0.75, capped at 1.0); housing score = condition 40 + space 20 + level 20 + fixtures 15 + storage 5; tier minimums 50/70/85 for tiers 3/4/5.
- 2026-12-30 — S8 part 2: needs move halfway per season toward targets (social a quarter); work-factor penalties start only at hunger > 50, fatigue > 60, warmth < 20, health < 50 so the well-fed seasonal economy baseline is exactly 1.0; health < 80 adds death risk; household satisfaction formula unchanged.
- 2026-12-30 — S8 part 2: evening HOME sub-slices (140–146 meal, then worker rest / shopper / worship / chores → socialising); one shopper per household = lowest-id living adult without a job; worship requires church open and religiousness ≥ 70.
- 2026-12-29 — S8: recipes planks (2 wood→1), firewood (1 wood→2), flour (2 food→1), bread (1 flour+1 wood→2), bricks (2 clay+1 wood→2); prices clay 1 / planks 6 / firewood 2 / flour 4 / bread 4 / bricks 4; yearly trader limits 60 / 60 / 100 / 60 / 80 / 50; one order per workshop; raw inputs only bought from the trader (processed inputs like flour must be produced).
- 2026-12-29 — S8: the representative-day ration is allocated before production in the settlement path too, so day-run and off-screen households are identical; wear values are snapped to 4 decimals.
- 2026-12-29 — S7: ration leaves household stock at day start; meals 40% breakfast / 30% midday / 30% evening; workers carry 30% as packed food; settlement finishes uneaten rations; shortage gives a proportional partial ration.
- 2026-12-29 — S7: spoilage 10% of food above storage capacity at season end; capacity 60 + 30 per house level above 1 + 20 with a storage chest; recorded in `spoilage_records`.
- 2026-12-29 — S7: government workshop items can be sold to households at market value (internal transfer, ledger `equipment_sale`).
- 2026-12-29 — S6 service costs: school 150.00, church 120.00, healer 100.00; learning: school literacy `5 + Intellect/20`, knowledge `+3`, home `+2`, work knowledge `+1`, apprentice skill ×2, church drift `+1` from age 6.
- 2026-12-29 — S2: `EventBus` shared-instance `RefCounted` (no autoload); save schema stays at version 1 with a migration hook.
- 2026-12-29 — S1: material budget 10 per building, LOD1 at 4 materials, 80 m switch distance.
- 2026-12-29 — S0 gate approved; `docs/PROGRESS.md` created by owner approval (New_Roadmap §0.7).
- Earlier: `docs/` is read-only unless the owner explicitly approves a specific change; work reports live in `report/<task-name>/`.

## Decisions needed from the owner

- Playtest feedback on S6/S7 (services, learning, day meals, spoilage).
- After S7: start **S8** (production recipes, workshops, house condition, personal needs) or close the **S5 200-season** evidence and S4 buyer order first.
- Whether to cast free-form history payloads so the first save/load cycle is byte-identical too.
