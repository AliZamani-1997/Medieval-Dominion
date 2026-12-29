# S0 — Audit and baseline

**Date:** 2026-12-29
**Status:** Completed — waiting for owner approval of the S0 gate
**Roadmap:** `docs/roadmap/New_Roadmap.md` S0 (adopting the new roadmap after the M00–M08 roadmap was completed)

## Requested

Continue the project by adopting `docs/roadmap/New_Roadmap.md` and completing **S0 — Audit and baseline**: inventory of the existing project, confirmed toolchain and test setup, a measured baseline, and a document comparison.

## Done

- **Headless test runner added:** `tests/run_all.gd` runs every suite in `tests/` in its own Godot process, prints one `SUITE` line per suite and a `SUMMARY` line, and exits 1 if any suite fails. There was no single runner before (only nine standalone scripts). No plugins used.
- **Project imported:** the `.godot/` cache was missing in this checkout; `godot --headless --path . --import` rebuilt it (135 import steps, `materials/` unchanged at 114 shared materials).
- **Inventory and document comparison:** below.
- **Baseline measured:** below.
- **Folder README updated:** `tests/README.md`.

## Environment

| Item | Value |
|---|---|
| Engine | Godot 4.8.stable.official.6b1d9928d (`C:\Godot_v4.8`) — matches the documents |
| Renderer | `gl_compatibility` in `project.godot`; real run reports `OpenGL API 3.3.0 NVIDIA 572.60 - Compatibility` |
| Blender | 5.3 (`Config`: `C:\Program Files\Blender Foundation\Blender 5.3`) |
| Autoloads | None. `GameSession` and `GameSettings` are static `class_name` helpers |
| Test setup | 9 standalone `SceneTree` suites + `tests/run_all.gd`; no plugins |
| Main scene | `scenes/main_menu.tscn` (project main scene); `scenes/main.tscn` is the game scene |

## Verification

- **All suites pass** via `godot --headless --path . --script res://tests/run_all.gd` (about 19 s):

```text
SUITE test_society       checks=315 failures=0 exit=0 PASS
SUITE test_family        checks=100 failures=0 exit=0 PASS
SUITE test_economy       checks=90 failures=0 exit=0 PASS
SUITE test_military      checks=421 failures=0 exit=0 PASS
SUITE test_ui            checks=117 failures=0 exit=0 PASS
SUITE test_visuals       checks=109 failures=0 exit=0 PASS
SUITE test_animals       checks=69 failures=0 exit=0 PASS
SUITE test_weather       checks=23 failures=0 exit=0 PASS
SUITE test_challenges    checks=85 failures=0 exit=0 PASS
SUMMARY suites=9 passed=9 checks=1329 failures=0
```

- **Main scene headless** (`--headless --quit-after 10`): exits 0, no script errors.
- **Baseline benchmark** (`tools/benchmark.gd`, `scenes/main.tscn`, 1600x900, vsync off, 120 frames, quality preset argument):

| Preset | Avg ms | FPS | Min ms | Max ms | Draw calls | Primitives | Static memory |
|---|---|---|---|---|---|---|---|
| Low | 18.55 | 53.9 | 8.99 | 35.01 | 1354 | 678,821 | 92.4 MB |
| Medium | 18.39 | 54.4 | 7.34 | 34.56 | 1351 | 678,799 | 92.4 MB |
| High | 18.34 | 54.5 | 7.66 | 34.58 | 1354 | 678,821 | 92.4 MB |
| Ultra | 18.79 | 53.2 | 10.08 | 35.69 | 1354 | 678,821 | 92.4 MB |

- **Baseline note:** the M06 report recorded ~70 ms (14 FPS) on an AMD Radeon R7 350 through ANGLE. Today the same tool selected the **NVIDIA GeForce GTX 950M** (the target class from Design Decisions) and the main scene clears 30 FPS on every preset. The seven benchmark scenes of `docs/architecture/Graphics.md` §17 are still missing, so the S13 gate is not met yet.

## Project inventory (S0 item 1)

**Scenes (3):** `scenes/main_menu.tscn` (main menu, project main scene), `scenes/main.tscn` (game scene: clock, society, camera, built in code), `scenes/test_stage.tscn` (M00 visual test stage).

**Autoloads:** none. Cross-scene state is static (`GameSession.load_on_start`, `GameSettings`).

**Scripts (59 `.gd`, 10,957 lines):**

| Folder | Files | Role |
|---|---|---|
| `scripts/` | 8 | `main`, `time_controller`, `isometric_camera`, `save_manager`, `stage_builder`, `test_stage`, `game_session`, `game_settings` |
| `scripts/society/` | 5 | `person_data`, `household_data`, `job_definition`, `population_manager`, `society_rules` |
| `scripts/economy/` | 2 | `treasury` (single `transfer` ledger), `market` (fixed prices, trader limits, item stock) |
| `scripts/items/` | 2 | `item_definition`, `item_instance` (clothing/tools/furniture) |
| `scripts/simulation/` | 4 | `daily_schedule` (visual day), `weather_controller`, `worker_visual`, `worker_visual_manager` |
| `scripts/animals/` | 4 | `animal_species_definition`, `animal_data`, `animal_manager`, `animal_visual_manager` |
| `scripts/challenges/` | 4 | `challenge_definition`, `challenge_instance`, `difficulty_profile`, `challenge_manager` |
| `scripts/military/` | 1 | `military_manager` |
| `scripts/military/soldiers/` | 8 | service profile, skills, roles, training, policy, rules, performance calculator |
| `scripts/military/equipment/` | 10 | definitions/instances, loadouts, templates, recipes, jobs, repair, salvage, `equipment_manager` |
| `scripts/ui/` | 10 | `ui_icons`, `ui_theme`, `main_menu`, `settings_panel`, `pause_menu`, `game_hud`, `society_panel`, `military_panel`, `challenge_panel`, `game_over_panel` |
| `scripts/world/` | 1 | `world_decor` (town buildings, roads, pond, MultiMesh trees/grass, weather visuals, quality presets) |

**Resources (85 `.tres`):** 5 jobs, 12 items (4 clothing, 4 tools, 4 furniture), 7 animal species, 10 challenges, 9 equipment definitions, 9 production recipes, 9 salvage recipes, 4 equipment templates, 1 service policy, 7 skills, 6 roles, 6 training programs.

**Assets:** 73 curated GLBs in `assets/models/` (18 buildings, 10 characters/soldiers/militia, 7 skinned animals, 3 trees, 35 single crop plants), 114 shared materials in `materials/`, 62 SVG icons in `assets/ui/icons/`.

**What already works (M00–M08):** simulation clock with pause/speed/end-season; eight founders, jobs and output formula; households, reserves, loans, first-year fixture; aging, births, deaths, inheritance, orphans, newcomers; clothing/tools/furniture with wear, repair and living-standard tiers; satisfaction with modifiers and thresholds; soldiers (professional + militia), training, roles, wages, morale; equipment definitions/instances, templates/loadouts, workshop production, repair, recovery, salvage; seven animal species with hunting, breeding, background populations, domestication, husbandry, wolves; weather with visuals and quality presets; challenges (simulation + random events, severity, chains, responses, configurable failure, difficulty, history); main menu, settings, pause menu, icon HUD, society/military/challenge panels, game-over overlay; villager and soldier bodies with daily routine and service model swaps; save/load (version 1) for every manager.

**Combat, siege and building-health code:** none found. The only related code is equipment-side: `EquipmentManager` battlefield recovery registry and abstract equipment damage (`equipment_manager.gd`), plus equipment durability. No unit, command, combat, siege or structure-damage system exists.

## Document comparison (S0 item 4)

Status keys: **exists** = implemented and tested; **partial** = some parts implemented; **missing** = not implemented; **conflicting** = docs disagree with each other or with the project.

| Stage | Status | Evidence / gap |
|---|---|---|
| S0 Audit and baseline | done now | This report + `tests/run_all.gd`; gate awaits owner approval |
| S1 Asset pipeline slice | partial | Export script works (44 GLBs / 19 MB last run; `export/` is gitignored and currently empty). 18 buildings imported through `res://tools/medieval_post_import.gd`, 114 shared materials. **Material target not met:** 1 of 18 buildings has ≤10 materials (`BLD_Sawmill_L1` = 10); the rest have 11–24. LOD, collision and navigation obstacles missing. No 30-building profile |
| S2 Foundations | mostly exists | Clock, stable IDs, seeded RNG with saved state, ledger/accounts, ownership/custody inventory, finite market stock, versioned save/load all present and tested. **Event bus missing** (per-manager signals only). No save migration (v1 only) |
| S3 Founders and jobs | exists | 8 founders, age 18–25, born attributes 20–80, literacy 0–40, knowledge 10–40, religiousness 0–100, sex offsets; 5 job resources; `WorkerVisual.person_id`; walk speed `1.7*(0.8+Speed/250)`; star-rated assignment panel. Tested |
| S4 Households and first economy | mostly exists | Capacity 5/6/8, output formula, farm multipliers, food/firewood, prices 1/2/3, fees 0.2/0.5/1, tax 10%, wage 25, trader limits 200/100/80, treasury 1000, founders 30 food/8 wood/0 coins, loans; first-year fixture reproduces (436 coins, treasury +44.4). **Gap:** Society §6 buyer order "other families, then government, then trader" is not implemented — households sell only to the trader |
| S5 Generations | exists (gate evidence short) | Aging, 0.5 apprentice, pregnancy rules, inheritance + upbringing, 20% leaving share, death formula, estates/orphans/guardians, house closure, kinship (first cousins blocked), newcomers. Gate test runs **110 seasons** (4 generations, 65 people); the roadmap asks 200 |
| S6 Satisfaction, services, first events | partial | Satisfaction model and thresholds exist; `has_church` / `has_school` / `has_healer` flags affect satisfaction and death, but **nothing in gameplay sets them** (the buildings exist only as visuals in `world_decor.gd`). **Literacy / knowledge / religiousness drift missing** (only job skills grow). Challenge core, detection, random events, chains, responses, failure config, difficulty, notifications and panel exist. **Goals:** only 20 (`POPULATION_GOAL`); the 50 goal is missing. First-playable 30-minute owner playtest not done |
| S7 Household depth | partial | Budget, reserves, purchase priority, clothing/tools wear/repair/effects exist. **Personal inventory and the representative-day ration are missing:** consumption settles at season end only; `DailySchedule` is visual; `packed_food` and `house_condition` fields exist but are unused. Of the 14 scenarios in Closed Living Economy §23.5, daily meal/packed-food, workshop buy-produce-sell and spoilage scenarios are not implemented |
| S8 Production and living standards | partial | Furniture items and living-standard tiers exist; house condition is a stored field only; workshops exist for military equipment only. **Missing:** data-driven recipes for planks, firewood, flour, bread, bricks; personal needs; full daily routines; near/distant simulation for people |
| S9 Animals | exists | 7 species, identity, hunting, breeding, mortality, background populations with growth credit, taming/domestication, husbandry products, wolf threats, save/load; 69 checks. Not verified: Animal §24 performance on large populations, in-engine animation check of the animal clips |
| S10 Equipment and industry | partial | Equipment definitions/instances, slots, ownership/custody, templates, loadouts, attribute effects, workshop production, repair, recovery, salvage exist and are tested. **Missing:** iron/copper smelting chains, leather and textiles, tool production chains — recipes consume `iron` and other bought materials directly |
| S11 Soldiers | exists | Service profiles on existing `person_id`, professional + militia, lifecycle, roles, skills, training, morale, wages, equipment, recovery/salvage, save/load; 421 checks; recruiting the best woodcutter halves wood output (10.0 vs 20.0). Combat and units are not designed (New_Roadmap §9) and none exist |
| S12 Full challenge system | exists | Phases 3–7 implemented and tested (85 checks). Challenge §16: 12 of 13 acceptance items covered by tests; large-map/long-run performance not measured |
| S13 World and visuals | partial | Town buildings, roads, pond, rocks, MultiMesh trees/grass, snow plane, CPU rain/snow, fog, weather visuals, four quality presets exist; ground is flat (no terrain mesh). **Missing:** procedural regional maps with chunking, day cycle, water shader/animation, attachable equipment on characters, the seven Graphics §17 benchmark scenes. Main scene 53–54 FPS on GTX 950M |
| S14 Release quality | partial | Menus, settings, pause menu, HUD, icon panels, tooltips, game-over overlay exist. **Missing:** tutorial, balance passes, long-run/large-village tests, save migration, export builds (`export/` empty, no export presets) |

## Conflicts found (reported before coding, per New_Roadmap §0)

1. **Material budget table is stale.** `Design Decisions §3` lists buildings at L1 16–22 / L2 34–39 / L3 35–41 materials. Measured today: L1 10–24, L2 13–22, L3 21–23 (material merging in the M06 export). The ≤10-materials target is still not met (17 of 18 buildings above it). Docs untouched; table needs an owner-approved update.
2. **Old roadmap M03 overstates Closed Living Economy Phases A–G.** Phase C (personal inventory, packed food) and parts of F/G (personal needs, daily accounting) are not implemented; the old M03 report says Phase A–G. New_Roadmap S7/S8 correctly treat them as open.
3. **Buyer order (Society §6) not implemented.** "Other families, then government, then trader" exists in the document; the code sells surplus and buys shortfall only through the trader.
4. **S6 goal 50 missing.** Design Decisions §1 and New_Roadmap S6 name optional goals at 20 and 50 people; only 20 is implemented and shown in the HUD.
5. **S5 gate evidence is 110 seasons, not 200.** `tests/test_family.gd` runs 110 seasons with the auto-player (4 generations, 65 people).
6. **Old roadmap M06 exit vs M06 report.** The old exit asks 20 imported buildings at 60 FPS; the M06 report recorded 14 FPS on an R7 350/ANGLE; today the main scene (17 building instances) runs 53–54 FPS on the GTX 950M. The 7 benchmark scenes remain unbuilt.
7. **Structure mapping (not a conflict, adaptation per New_Roadmap §2):** there is no `scripts/core/`, `scripts/family/`, `scripts/production/` or `tools_blender/`. Clock/IDs/save live in `scripts/`, family logic in `scripts/society/population_manager.gd`, production in `scripts/military/equipment/`, Blender tools in `tools/blender/`.
8. **Project skill catalog is stale (not in `docs/`):** `.workbuddy-ai/skills/medieval-blender-assets/SKILL.md` still says single-plant crop export is not built (it is: 35 `VEG_Crop_*_S0..S4` GLBs) and omits `medieval_character_export.py`, `medieval_town.py`, `medieval_town_export.py`, `medieval_world_export.py`.
9. **Stray empty `wanted/` folder** at the repo root (untracked); the convention puts wanted files in `tools/blender/wanted/`.

## Mapping of the old roadmap (M00–M08) onto New_Roadmap stages

| Old milestone | New stages |
|---|---|
| M00 Foundation and asset pipeline | S0 (audit), S1 (asset slice), S2 (foundations) |
| M01 Society MVP | S3, S4 |
| M02 Households and generations | S4, S5, S6 (satisfaction) |
| M03 Closed living economy | S7, S8 (partial), S2 (ledger/inventory) |
| M04 Military | S10 (equipment), S11 (soldiers) |
| M05 Animals, weather, challenges | S9, S12, S13 (weather visuals) |
| M06 Graphics and performance | S13 |
| M07 Interface | S14 |
| M08 Living village visuals | S13 |

## S0 checklist

- [x] Scenes, autoloads, scripts, resources and working systems listed (including combat/siege/building-health check: none exist).
- [x] Godot version (4.8.stable), renderer (GL Compatibility) and test setup confirmed; headless runner `tests/run_all.gd` added without plugins.
- [x] FPS, frame time, draw calls and memory recorded in the representative scene (`scenes/main.tscn`, all four presets).
- [x] Project compared with the documents: exists / partial / missing / conflicting.
- [ ] **Gate:** written audit and baseline approved by the owner (pending).

## Docs touched

- None. (`docs/` was read only. Creating `docs/PROGRESS.md`, requested by New_Roadmap §0.7, needs explicit owner approval — asked separately.)

## Open items / Next steps

- Owner decision: approve this S0 audit and baseline (gate).
- Owner decision: permission to create `docs/PROGRESS.md` (stage, finished tasks, open problems, decisions taken) as New_Roadmap §0.7 requires.
- After the gate: **S1 — asset pipeline slice** (material merge to ≤10 per building, LOD/collision/navigation, 30-building profile) in parallel with **S2 gate confirmation** (event bus decision, save-migration policy). Then S6 first playable (services + literacy drift + goal 50) per the roadmap order.
- Docs updates suggested to the owner (not applied): refresh the Design Decisions §3 material table; update the old M03/M06 status lines; align the `medieval-blender-assets` skill catalog.
