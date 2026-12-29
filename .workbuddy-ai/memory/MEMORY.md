# Medieval Dominion — Project Memory

## Mandatory standing rule

**Always use the skills inside this project.** Load `medieval-project-skills` (index) and follow every project skill under `.workbuddy-ai/skills/` at the start of every task, regardless of topic.

Project skills:
- `medieval-project-skills` — mandatory entry index; keep it updated when skills change.
- `medieval-blender-assets` — all 3D items authored in Blender; always reuse `tools/blender/` first; category separation; `wanted/<item>.md` for missing Blender-owned items; `docs/architecture/blender_godot_task_split.md` is the ownership reference.
- `medieval-folder-readmes` — every project folder has a concise English `README.md`; update in the same operation as any file/folder change.
- `medieval-naming-conventions` — asset prefixes, hand-off names, Godot/data IDs, doc/tool names; `docs/rules/Medieval_Dominion_Design_Decisions.md` wins conflicts.
- `medieval-docs-and-reports` — `docs/` is read-only reference; explicitly ask the user before any docs change; work reports in `report/<task-name>/`.
- Nine rule skills `medieval-rule-*` — one per file in `docs/rules/`; `medieval-rule-design-decisions` has highest precedence.

## Toolchain

Godot 4.8 (`C:\Godot_v4.8`), Blender 5.3 (`C:\Program Files\Blender Foundation\Blender 5.3`), per root `Config`. GL Compatibility; project root = repo root; `res://tools/medieval_post_import.gd`; curated GLBs in `assets/models/`, materials in `materials/`, `export/` git- and Godot-ignored. Run `godot --headless --path . --import` after a fresh checkout (no `.godot/`).

## Current state

Branch `roadmap/initial`: M00–M08 of own `docs/roadmap/Roadmap.md` complete (commits b4abd49…4fbaa5a; reports in `report/m04-military/` … `report/m08-living-village/`). Owner added `docs/roadmap/New_Roadmap.md` (S0–S14); work now follows it, one stage at a time.

- **S0 audit and baseline done, owner-approved** (report `report/s0-audit/README.md`). `tests/run_all.gd` runs all suites headless. Baseline main scene 18.34–18.79 ms (53–54.5 FPS), 1351–1354 draw calls, ~678.8k primitives, 92.4 MB static memory on GTX 950M.
- **S1 asset pipeline slice done, owner approved** (report `report/s1-asset-pipeline/README.md`): `medieval_export.py` collapses building materials to ≤10 (clustered shades, name `<Prefix>_<Type>_<hex>`) and writes `_LOD1.glb` proxies (25% tris, 4 materials); 18 curated buildings + LOD1 in `assets/models/`, 186 materials rebuilt; `StageBuilder.spawn_model` adds collision box, `NavigationObstacle3D`, 80 m LOD1 switch; `tools/benchmark_buildings.gd` 30-building profile: draw calls 1391→658 (view 75), 914→436 (view 34), frame time flat, memory +14.5 MB; `tests/test_assets.gd` 254 checks. Screenshots `screenshots/s1_*.png`.
- **S2 gate confirmed** (report `report/s2-foundations/README.md`): `scripts/core/event_bus.gd` (`EventBus.shared()`, no autoload; signals season_processed, money_transferred, challenge_started/resolved, game_over; emitted by Treasury, PopulationManager, ChallengeManager); `SaveManager.migrate()` hook (schema v1); `tests/test_foundations.gd` 47 checks (clock, IDs/RNG, ledger conservation, save→load→save identical, second cycle byte-identical).
- **S6 services/learning/goals done, gate pending owner playtest** (report `report/s6-services/README.md`): `PopulationManager.open_service()` school 150.00 / church 120.00 / healer 100.00 (treasury→trader, ledger `service_<id>`); `_update_person_learning()` school literacy `5+Intellect/20` + knowledge +3 (ages 6–17 not apprenticed), home literacy +2 with literate adult, work knowledge +1, apprentice skill ×2, church religiousness +1 from age 6; `population_goal()` 20 then 50; society panel services row (icons school/church/healer, catalog 65); `tests/test_services.gd` 44 checks; screenshot `screenshots/s6_services.png`.
- Open gaps: S4 buyer order, S5 200-season gate test, S6 owner playtest, S7 personal inventory/daily ration, S8 production recipes, S10 industry chains, S13 terrain/benchmark scenes, S14 tutorial/export builds. No combat/siege/building-health code.
- `docs/PROGRESS.md` exists (owner-approved) and is kept current; `docs/` otherwise read-only. Pending owner decisions: S6 playtest feedback, whether to cast history payloads for byte-identical first saves, next stage S7/S8.

## Tests

`godot --headless --path . --script res://tests/run_all.gd` → 12 suites, 1674 checks: foundations 47, society 315, family 100, economy 90, military 421, ui 117, visuals 109, animals 69, weather 23, challenges 85, assets 254, services 44.
