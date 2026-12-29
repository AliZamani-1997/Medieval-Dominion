# Medieval Dominion — Progress

Live status for `docs/roadmap/New_Roadmap.md` (S0–S14). Read this at the start of every session and keep it current: stage, finished tasks, open problems, decisions taken. Full evidence lives in `report/<task-name>/`.

## Current stage

**S1 — Asset pipeline slice: tasks done, waiting for owner approval of the look (gate).**
S2 gate confirmation runs in parallel (foundations already exist; see open problems).

## Finished stages and tasks

- **S0 — Audit and baseline (done, owner-approved 2026-12-29)** — report `report/s0-audit/README.md`.
  - Inventory: 3 scenes (`main_menu.tscn` is the project main scene, `main.tscn`, `test_stage.tscn`), no autoloads, 59 scripts, 85 resources, 73 GLBs, 114 shared materials, 62 icons. No combat, siege or building-health code.
  - Toolchain confirmed: Godot 4.8.stable, GL Compatibility; Blender 5.3.
  - Headless runner `tests/run_all.gd`; baseline main scene 18.34–18.79 ms (53–54.5 FPS), 1351–1354 draw calls, ~678.8k primitives, 92.4 MB static memory on GTX 950M.
- **S1 — Asset pipeline slice (tasks done 2026-12-29, gate pending owner look approval)** — report `report/s1-asset-pipeline/README.md`.
  - Blender export (`medieval_export.py`, `medieval_town_export.py`): materials collapsed to 10 or fewer per building (closest shades clustered, averaged colour in the `<Prefix>_<Type>_<hex>` name); `_LOD1.glb` proxies (25% triangles, 4 materials) written for every building.
  - 18 curated buildings replaced in `assets/models/` with LOD1 proxies; `materials/*.tres` rebuilt (186 shared materials); every curated building uses 10 materials.
  - `StageBuilder.spawn_model` adds static collision box, `NavigationObstacle3D` and 80 m LOD1 switching to buildings.
  - `tools/benchmark_buildings.gd` (30 buildings): draw calls 1391 → 658 at view 75 and 914 → 436 at view 34; primitives 1.0M → 0.63M / 0.81M → 0.54M; frame time unchanged within noise; static memory +14.5 MB.
  - `tests/test_assets.gd` (254 checks); all 10 suites pass (1583 checks).
  - Screenshots `screenshots/s1_*.png`.

## Earlier milestones (own roadmap M00–M08, complete)

M00 foundation, M01 society, M02 family/inheritance/loans/save-load, M03 living economy, M04 military, M07 interface, M08 living village, M05 world simulation, M06 graphics — commits `b4abd49` … `4fbaa5a`; reports `report/m04-military/` … `report/m08-living-village/`. These map onto New_Roadmap stages S0–S14 as listed in `report/s0-audit/README.md`.

## Open problems

- **S2:** no event bus (per-manager signals only); no save migration path (version 1 only); "save → load → save identical" is covered per manager but has no single gate test.
- **S4:** Society §6 buyer order (other families, then government, then trader) is not implemented; households sell and buy only through the trader.
- **S5:** gate test runs 110 seasons, roadmap asks 200.
- **S6:** `has_church` / `has_school` / `has_healer` are never set in gameplay (visual buildings only); literacy, knowledge and religiousness never drift; the 50-person goal is missing; first-playable owner playtest not done.
- **S7/S8:** personal inventory, representative-day ration, personal needs, production recipes (planks, firewood, flour, bread, bricks) and near/distant people simulation are missing; `packed_food` and `house_condition` are stored fields only.
- **S10:** no iron/copper smelting, leather or textile chains (equipment recipes consume bought materials directly).
- **S13:** no terrain mesh, procedural regional maps, day cycle, water animation or attachable equipment; the seven Graphics §17 benchmark scenes are not built; navigation region bake still to come when pathfinding is designed.
- **S14:** no tutorial, balance passes, save migration or export builds.
- Docs drift (owner approval needed to edit `docs/`): Design Decisions §3 material table (16–22 / 34–39 / 35–41) is stale against measured 10 / 10 / 10; old `Roadmap.md` M03/M06 status lines are out of date.

## Decisions taken

- 2026-12-29 — S1 material budget fixed at 10 per building with LOD1 at 4 materials and 80 m switch distance.
- 2026-12-29 — S0 gate approved; S1 started, S2 gate confirmed in parallel.
- 2026-12-29 — `docs/PROGRESS.md` created by owner approval (New_Roadmap §0.7).
- Earlier: `docs/` is read-only unless the owner explicitly approves a specific change; work reports live in `report/<task-name>/`.

## Decisions needed from the owner

- S1 look approval (see `screenshots/s1_*.png` and `report/s1-asset-pipeline/README.md`).
- Whether to add a central event bus in S2 or keep per-manager signals.
- Save-migration policy (keep version 1 until the first format change, or add a migration registry now).
