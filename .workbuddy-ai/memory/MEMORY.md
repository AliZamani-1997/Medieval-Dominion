# Medieval Dominion — Project Memory

## Mandatory standing rule

**Always use the skills inside this project.** Load `medieval-project-skills` (index) and follow every project skill under `.workbuddy-ai/skills/` at the start of every task, regardless of topic.

Project skills:
- `medieval-project-skills` — mandatory entry index; keep it updated when skills change.
- `medieval-blender-assets` — all 3D items authored in Blender; always reuse `tools/blender/` first; category separation; `wanted/<item>.md` for missing Blender-owned items; `docs/architecture/blender_godot_task_split.md` is the ownership reference.
- `medieval-folder-readmes` — every project folder has a concise English `README.md`; update in the same operation as any file/folder change.
- `medieval-naming-conventions` — asset prefixes (`BLD_`, `CHR_`, `ANM_`, `WPN_`, `ARM_`, `VEG_`, `ENV_`, `VFX_`, `MAT_`, `TEX_`), hand-off names, Godot/data IDs, doc/tool names; `docs/rules/Medieval_Dominion_Design_Decisions.md` wins conflicts.
- `medieval-docs-and-reports` — `docs/` is read-only reference; explicitly ask the user before any docs change; work reports in `report/<task-name>/`.
- Nine rule skills `medieval-rule-*` — one per file in `docs/rules/`, preserve each system's invariants throughout implementation; `medieval-rule-design-decisions` has highest precedence.

## Toolchain

Godot 4.8 (`C:\Godot_v4.8`), Blender 5.3 (`C:\Program Files\Blender Foundation\Blender 5.3`), per root `Config`.

## Current milestone

Branch `roadmap/initial`: M00 foundation (`b4abd49`), asset-pipeline fix + low-contrast environment (`6cc485c`), visual test stage (`16b5d22`), M01 Society MVP (`0ed5b54`), M02 family/inheritance/loans/save-load (`928c7e6`), M03 living economy/items/clothing/tools/living standards/daily routine (`d6c43d3`), M04 military: Soldier System + Military Equipment System (`scripts/military/`, `resources/equipment/`, `resources/military/`, `tests/test_military.gd` 421 checks, report `report/m04-military/`), M07 interface: SVG icon family + `UiTheme`/`UiIcons`, main menu (`scenes/main_menu.tscn` = project main scene), settings, pause menu, `GameHud`, icon-driven society/military panels (`scripts/ui/`, `assets/ui/icons/`, `tests/test_ui.gd` 113 checks, report `report/m07-interface/`). M08 living village: 10 `CHR_*` character GLBs + `WorkerVisual`/`WorkerVisualManager` (`scripts/simulation/`, `tools/blender/medieval_character_export.py`, `tests/test_visuals.gd` 109 checks, report `report/m08-living-village/`), M05 world simulation: `scripts/animals/`, `scripts/challenges/`, `scripts/simulation/weather_controller.gd`, `resources/animals/`, `resources/challenges/` (69+23+85 checks, report `report/m05-world-simulation/`), M06 graphics: town GLBs (`medieval_town_export.py`), trees/animals (`medieval_world_export.py`), `scripts/world/world_decor.gd`, quality presets, `tools/benchmark.gd` (frame gate not met on dev machine, report `report/m06-graphics/`). New roadmap `docs/roadmap/New_Roadmap.md` (S0–S14) added by owner: own M00–M08 roadmap is now complete; next work follows New_Roadmap (S0 audit/PROGRESS.md, S6 services+challenges, S8 production, S9/S12, S1/S13 optimisation). Godot project root = repo root, GL Compatibility, `res://tools/medieval_post_import.gd`, curated GLBs in `assets/models/`, materials in `materials/`, `export/` git- and Godot-ignored. Tests: `test_society.gd` (315), `test_family.gd` (100), `test_economy.gd` (90), `test_military.gd` (421), `test_ui.gd` (117), `test_visuals.gd` (109), `test_animals.gd` (69), `test_weather.gd` (23), `test_challenges.gd` (85) — all pass.
