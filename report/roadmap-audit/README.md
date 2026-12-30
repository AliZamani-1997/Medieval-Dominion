# Roadmap audit — `docs/roadmap/New_Roadmap.md` (S0–S14)

**Date:** 2026-12-30
**Purpose:** review the roadmap from the beginning, tick every checklist line as done, partially done or open, with evidence, and show the next unfinished stage in order.
**Legend:** `[x]` done and tested · `[~]` partly done / done with noted gaps · `[ ]` not done (or owner action pending).

> `docs/roadmap/New_Roadmap.md` itself was **not edited** (docs are read-only reference; the owner-approved live status is `docs/PROGRESS.md`, which carries the same ticked checklist). A proposal to tick the checkboxes inside the roadmap file itself is in the reply to the owner.

## Summary

| Stage | Title | Status | Evidence |
|---|---|---|---|
| S0 | Audit and baseline | done | `report/s0-audit/README.md` |
| S1 | Asset pipeline slice | done | `report/s1-asset-pipeline/README.md` |
| S2 | Foundations | done | `report/s2-foundations/README.md`, `test_foundations.gd` (47) |
| S3 | Founders and jobs | done | `report/s3-founders-jobs/README.md`, `test_founders_jobs.gd` (90) |
| S4 | Households and first economy | done | `test_society.gd` (336), `test_economy.gd` (90), `test_household_depth.gd` (109), `test_s4_buyer_order.gd` (64), `report/s4-buyer-order/README.md` |
| S5 | Generations | done | `test_family.gd` (100), `test_s5_generations_gate.gd` (334), `report/s5-generations-gate/README.md` |
| S6 | Satisfaction, services, first events | done (owner 30-minute playtest not recorded) | `report/s6-services/README.md`, `test_services.gd` (44) |
| S7 | Household depth | done | `report/s7-household-depth/README.md`, `test_household_depth.gd` (109) |
| S8 | Production and living standards | done | `report/s8-production/README.md`, `test_production.gd` (128), `test_needs_housing.gd` (148) |
| S9 | Animals | done (noted gaps) | `report/s9-animals/README.md`, `test_s9_animals_gate.gd` (160), `test_animals.gd` (70) |
| S10 | Equipment and industry | done | `report/s10-industry/README.md`, `test_s10_industry.gd` (303), `test_military.gd` (421) |
| S11 | Soldiers | done (+ behaviour §5–§6 row) | `report/m04-military/README.md`, `report/s11-combat-training/README.md`, `test_military.gd` (421), `test_s11_combat_training.gd` (317) |
| S12 | Full challenge system | done | `report/s12-challenge-checklist/README.md`, `test_s12_challenge_checklist.gd` (129), `test_challenges.gd` (85) |
| S13 | World and visuals | mostly done — attachable equipment and target-hardware gate open | `report/s13-world-visuals/README.md`, `test_s13_world.gd` (73) |
| S14 | Release quality | mostly done — export build + clean-machine test need templates; human playtests open | `report/s14-release/README.md`, `test_s14_release.gd` (75), `tools/balance_sim.gd`, `tools/export_game.gd` |

Next unfinished stage in roadmap order: **S14 — Release quality** closing steps (install the Godot 4.8 export templates → build `export/windows/MedievalDominion.exe` → clean-machine test; human playtests; balance tuning) (S13 has one open line: attachable equipment visuals, and the benchmark gate needs the owner's target hardware).

## S0 — Audit and baseline — done
- [x] List scenes, autoloads, scripts, resources and what already works — `report/s0-audit/README.md`.
- [x] Confirm the Godot version (4.8), renderer (GL Compatibility) and test setup; headless runner added — `tests/run_all.gd`.
- [x] Record FPS, frame time, draw calls and memory in a representative scene — baseline 18.34–18.79 ms, 1,351–1,354 draw calls, ~678.8k primitives, 92.4 MB (S0 report).
- [x] Compare the project with the documents — S0 report comparison table.
- [x] **Gate:** written audit and baseline approved by the owner (2026-12-29).

## S1 — Asset pipeline slice — done
- [x] Run `medieval_export.py -- export` — 114 GLB files exported (S1 report).
- [x] Import `BLD_House_L2.glb` with `tools/medieval_post_import.gd`.
- [x] Check scale, pivot, orientation and surface detail from the game camera — `screenshots/s1_house_l2.png`, `s1_town.png`.
- [x] Reduce materials per building to 10 or fewer — 18 curated buildings rebuilt, 186 shared materials.
- [x] Add LOD, collision and navigation obstacles — `_LOD1.glb` proxies (25% triangles, 4 materials), static box collider, `NavigationObstacle3D`, 80 m switch distance.
- [x] Profile 30 buildings — draw calls 1,391 → 658 (view 75), 914 → 436 (view 34).
- [x] **Gate:** owner approved the look by moving on (2026-12-29); frame time recorded.

## S2 — Foundations — done
- [x] Simulation clock with pause, speed and a season-end event — `TimeController` (180 s seasons, 1×/2×/4×).
- [x] Stable IDs, seeded RNG, event bus — `IdGenerator`, `rng` states saved, `EventBus` shared instance.
- [x] Ledger and accounts (treasury, households, trader) — `Treasury.transfer` with reasons.
- [x] Inventory with ownership and transfer; finite market stock — `Market.item_stock`, household stocks.
- [x] Versioned save/load — `SaveManager` schema v1 with `migrate()` hook.
- [x] **Gate:** `test_foundations.gd` (47 checks): internal trade creates no money/goods, no negative account, save → load → save identical.

## S3 — Founders and jobs — done
- [x] Coin accounts instead of a single Gold value.
- [x] Eight founders (age 18–25, born-with 20–80, literacy 0–40, knowledge 10–40, religiousness 0–100) over 30 seeds.
- [x] `Worker` linked to `person_id`, walk speed `1.7 × (0.8 + Speed/250)`.
- [x] `JobDefinition` resources: farmer, woodcutter, quarryman, builder, guard.
- [x] Assignment panel with star rating per job.
- [x] **Gate:** `test_founders_jobs.gd` (90 checks): assign all eight → walk → work → season → save → load restores assignments, skill and bodies.

## S4 — Households and first economy — done
- [x] Houses (capacity 5 / 6 / 8) and household forming with the refusal rules.
- [x] Output = base × aptitude × skill × age × mood × modifiers (30 food, 20 wood, 15 stone).
- [x] Farm multipliers spring 0.5, summer 1.0, autumn 2.25, winter 0.25.
- [x] Food 10 per adult / 5 per child per season; firewood 1 per house, 5 in winter.
- [x] Prices 1 / 2 / 3, fees 0.2 / 0.5 / 1, sales tax 10%, wage 25.
- [x] Trader yearly limits 200 / 100 / 80; treasury 1,000; founders 30 food, 8 wood, 0 coins.
- [x] Purchases from households first, then government, then trader — `test_s4_buyer_order.gd` (64 checks): family-to-family first, government house materials from families first, trader last.
- [x] Loans: lend, recall in part or full, unpaid debt takes half of income.
- [x] **Gate:** first-year fixture (101.6, 98, 96, 96; treasury +44.4; 436 new coins) reproduced as the paper check in `test_society.gd` (note: the live game's first year differs because neighbours now buy from each other first and new workers lack tools — the roadmap says not to bend the numbers to fit).

## S5 — Generations — done
- [x] Aging, life stages, youth apprenticeship at 0.5 output.
- [x] Pregnancy: 15% per season, woman 18–40, house has room, a season of food stored, satisfaction ≥ 40; one season; max 6 births.
- [x] Inheritance of attributes, then upbringing.
- [x] New households take 20% of family savings by default.
- [x] Death from 55 at (age − 54)% per season, modified by hunger, cold, illness and care.
- [x] Estates, orphans, guardians, house closure (food/wood reserves inherited, debt beyond assets written off).
- [x] Kinship check (parent, child, sibling, first cousin) and newcomers when a house is empty and satisfaction ≥ 60.
- [x] **Gate:** `test_s5_generations_gate.gd` (334 checks): 200-season auto-player run with no invariant failure (6 generations, 265 births, 209 deaths, 142 alive), inheritance keeps every hundredth, save/load continuation, determinism.

## S6 — Satisfaction, services, first events — done (one owner action pending)
- [x] Household satisfaction with its modifiers and thresholds.
- [x] School, church, healer; literacy, knowledge, religiousness drift.
- [x] Challenge core, event bridge, shortage and food-crisis detection, notifications — M05 + S12.
- [x] Optional goals at 20 and 50 people; failure conditions configurable.
- [ ] **Gate — first playable:** "30 minutes of play with real decisions, no blockers. The owner playtests before any later stage." — code and tests are done (`test_services.gd` 44 checks, `test_ui.gd` main flow); the owner's 30-minute playtest is **not recorded** (owner action; later stages were built on the owner's instruction).

## S7 — Household depth — done
- [x] Household budget, reserves and purchase decisions.
- [x] Personal inventory; representative day: ration leaves stock, is eaten at meals or carried as packed food, never charged again.
- [x] Clothing and work tools with wear, repair and effects when missing.
- [x] **Gate:** the 14 scenarios in Closed Living Economy §23.5 pass — `test_household_depth.gd` (109 checks).

## S8 — Production and living standards — done
- [x] Data-driven recipes: planks, firewood, flour, bread, bricks (plus the S10 industry chains).
- [x] Workshops, furniture, house condition, living-standard tiers.
- [x] Personal needs, full daily routines, near/distant simulation.
- [x] **Gate:** visible and off-screen households give equivalent economic results — `test_production.gd` (128 checks), `test_needs_housing.gd` (148 checks).

## S9 — Animals — done (noted gaps)
- [x] Phase 1: deer and boar, identity, needs, hunting, yields, save/load.
- [x] Phases 2–3: reproduction, ecology, rabbit and wolf, herds, threats.
- [~] Phase 4: domestication, pens, feed, milk, eggs, meat, wool — domestication, pen capacity (household rule), feeding and work are built; husbandry products are abstracted as food and wool (milk, eggs and meat are not separate goods); no enclosure buildings, no draft equipment/carts, animal work only as plow cow.
- [~] Phase 5: background populations and LOD — background populations are built; visuals are distance-throttled (no separate low-poly animal LOD meshes).
- [x] **Gate:** the tests in Animal System §24 pass — `test_s9_animals_gate.gd` (160 checks), `test_animals.gd` (70 checks).

## S10 — Equipment and industry — done
- [x] Iron and copper chains, tools, leather, textiles — smelter, tannery, weaver, blacksmith, kettle hat consuming copper (`test_s10_industry.gd` 303 checks).
- [x] Equipment definitions and instances, slots, ownership — 10 definitions (`test_military.gd` 421 checks).
- [x] Loadouts, templates, attribute effects, workshop production.
- [x] **Gate:** inputs are consumed and outputs created exactly once.

## S11 — Soldiers — done (plus the S11 behaviour row)
- [x] Soldier phases 1–3: service profiles, performance, skills, roles, training.
- [x] Soldier phase 4: morale, needs, wages, militia compensation.
- [x] Equipment durability and repair, citizen-owned gear, recovery and salvage.
- [x] Soldier phases 5–6: loadouts, leave, discharge, death.
- [x] **Gate:** recruiting a worker removes their labour without duplicating the person or any item — `test_military.gd` (421 checks).
- [x] Character Behaviour System §5–§6 row (S11): call to arms, carried items → role, combat, squads/orders/stances, guard training — `test_s11_combat_training.gd` (317 checks).

## S12 — Full challenge system — done
- [x] Random and simulation events, chains, recovery, difficulty profiles, history.
- [x] **Gate:** the checklist in Challenge §16 passes — `test_s12_challenge_checklist.gd` (129 checks), `test_challenges.gd` (85 checks).

## S13 — World and visuals — mostly done
- [x] Test region: terrain, road, water, trees, grass, rocks, village — `TerrainRegion` (chunked heightmap, plateau, road corridors, lake), pond, region trees/rocks, world decor village (`test_s13_world.gd`).
- [~] Procedural regional maps in Godot, with chunking and MultiMesh — one deterministic 256 m region of 4 × 4 chunks with per-chunk MultiMesh vegetation; no multi-region streaming.
- [~] Characters and animals: skeletons, clips, attachable equipment — characters have skeletons and clips (M08), animals are animated GLBs; **attachable equipment visuals are not built** (no separate weapon/shield/armour meshes).
- [x] Lighting, day cycle, weather, seasons, water, particles — weather/seasons/particles (M06), day cycle (`DayCycle`), animated water shader (pond + lake).
- [x] Low / Medium / High / Ultra presets.
- [~] **Gate:** all seven benchmark scenes in Graphics §17 are measured — `tools/benchmark_scenes.gd` built and run on the dev machine: 5 of 7 scenes hold 30 FPS at High, `mixed_scene` 29.8 FPS, `dense_forest` needs Low (40.8 FPS); the full main scene is 66.8–81.4 ms (12–15 FPS, CPU-bound) as already recorded in M06. 30 FPS on the **target hardware (GTX 950M class)** is not verified by the owner.

## S14 — Release quality — mostly done (2026-12-30)
- [x] Menus, settings, tutorial, management panels, tooltips — menus, settings, panels and tooltips were built in M07 (extended through S12); the guided tutorial is new: `TutorialManager` (four steps: jobs → end season → workshop order → challenges panel) + `TutorialOverlay` card + main wiring, saved as `"tutorial"` (schema v2).
- [~] Balance passes with headless simulations and playtests — `tools/balance_sim.gd` runs 200-season headless passes (seeds 11/12/13, challenges on/off; results in `report/s14-release/README.md`); 25 headless suites (3,920 checks) including long runs; **no human balance passes / playtests recorded** (owner playtest items are open in `docs/PROGRESS.md`).
- [x] Long-run, large-village and save-migration tests — S5 200-season gate (334 checks), S12 120-season run, `tests/test_s14_release.gd` large village (248 people / 64 households, 12 full seasons, invariants, avg 76–79 ms/season, identical reloaded copy) and SaveManager schema v2 with the `v1_to_v2` migration tested from real v1 and v2 files.
- [~] Export builds and test them on a clean machine — `export_presets.cfg` (Windows Desktop → `export/windows/MedievalDominion.exe`, embed PCK, x86_64, tests/tools/report/docs excluded) and `tools/export_game.gd` (dry run + template check, verified) are in place; the Godot 4.8 export templates are not installed on this machine, so **no binary was built and no clean-machine test was run**.
- [~] **Gate:** no known crash or save-corrupting bug — all 25 suites green (3,920 checks), main scene headless clean, v1→v2 migration tested; no release build testing yet.

## Notes from the audit

- The stage order was followed except that the behaviour rule (Character Behaviour System) added S11 ahead of S10; S10 was then completed before S12.
- S6's owner playtest gate is the only gate that was never formally recorded; the owner instructed work to continue through S7–S14.
- Open owner decisions are listed in `docs/PROGRESS.md` (§11/§12 age curve and growth, target-hardware benchmark confirmation, S14 export templates / balance tuning / human playtests, 38 pending `ui_*` icons in `icons/WANTED.md`).
