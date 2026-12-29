# S1 — Asset pipeline slice

**Date:** 2026-12-29
**Status:** Completed — waiting for owner approval of the look (gate)
**Roadmap:** `docs/roadmap/New_Roadmap.md` S1 (parallel with S2 gate confirmation; S2 findings are in `docs/PROGRESS.md`)

## Requested

After the S0 gate was approved, run **S1 — Asset pipeline slice**: re-run the Blender export, confirm the `BLD_House_L2` import path, reduce materials to 10 or fewer per building, add LOD, collision and navigation obstacles, and profile 30 buildings on the target hardware.

## Done

- **Blender material collapse** (`tools/blender/medieval_export.py`, shared by `medieval_town_export.py`):
  - `collapse_materials()` runs after the existing same-base merge: remaining materials are clustered by sRGB colour distance (roughness, metallic and glow mismatch as penalties), each cluster averages its members' base colours weighted by face count, keeps the dominant member's roughness/metallic/glow/bump extras, and is renamed `<Prefix>_<Type>_<hex>` so shared material files only match when the shade matches. Hard limit: 10 materials per building.
  - **LOD1 proxy**: `export_lod1()` writes `<name>_LOD1.glb` next to every building (25% triangles, 4 materials, `_LOD1` material suffix).
  - Export runs: `medieval_export.py -- export/models` → 53 files (9 buildings + 9 LOD1 + 35 plants, 24 MB); `medieval_town_export.py -- export/models` → 54 files (27 + 27 LOD1); `export/models/` (git-ignored) 97 MB.
  - 18 curated buildings copied to `assets/models/` with their LOD1 proxies (39 MB); `materials/*.tres` deleted and rebuilt by `godot --headless --path . --import` → 186 shared materials, no `.001` or stale names.
- **Material result:** every curated building now uses **10 materials** (was 10–24; only `BLD_Sawmill_L1` already met the target) and every LOD1 uses 4. Triangles stay within budgets: 14.5k–19k (L1), 20.4k–31k (L2), 43.9k–57.9k (L3).
- **Godot spawn extras** (`scripts/stage_builder.gd`): `StageBuilder.spawn_model` keeps its signature; for `BLD_*` models it now adds:
  - `Collision` — `StaticBody3D` on layer 1 with one `BoxShape3D` footprint from the combined mesh AABB.
  - `NavObstacle` — `NavigationObstacle3D` (radius = half the larger footprint side, height = AABB height, `affect_navigation_mesh = true`, `avoidance_enabled = false`) ready for navmesh baking.
  - LOD switching — detailed meshes get `visibility_range_end = 80 m`; the `LOD1` child proxy gets `visibility_range_begin = 80 m` (Godot auto-LOD generation at import stays on). Crops and other props are untouched.
- **Profile tool:** `tools/benchmark_buildings.gd` spawns 30 buildings (all 18 curated models plus repeats) on a 6×5 grid and prints frame time, FPS, draw calls, primitives and static memory.
- **Tests:** `tests/test_assets.gd` (254 checks) verifies material and triangle budgets, LOD1 proxies, collision/obstacle/LOD nodes for every curated building, and that crops stay plain models. Registered in `tests/run_all.gd` (now 10 suites, 1583 checks).
- **Screenshots:** `screenshots/s1_village.png`, `s1_house_l2.png`, `s1_town.png`, `s1_lod_far.png`, `s1_test_stage.png`.
- **READMEs / skills:** `assets/models/README.md`, `materials/README.md`, `tests/README.md`, `tools/README.md`, `screenshots/README.md`, `report/README.md`; `medieval-blender-assets` catalog and `medieval-naming-conventions` (`_LOD1` suffix) updated.

## Verification

- **All 10 suites pass** (`tests/run_all.gd`): society 315, family 100, economy 90, military 421, ui 117, visuals 109, animals 69, weather 23, challenges 85, assets 254 → **1583 checks, 0 failures**.
- **30-building profile** (`tools/benchmark_buildings.gd`, 1600x900, 120 frames, NVIDIA GeForce GTX 950M, OpenGL 3.3):

| Scene | Before (S0 baseline) | After |
|---|---|---|
| 30 buildings, view 75 (all on screen) | 11.59–11.81 ms (86.3 FPS), 1391 draw calls, 1,005,066 primitives, 71.8 MB | 11.72 ms (85.3 FPS), 658 draw calls, 634,556 primitives, 94.5 MB |
| 30 buildings, view 34 (default zoom) | 10.35 ms (96.6 FPS), 914 draw calls, 806,590 primitives, 72.2 MB | 10.63 ms (94.0 FPS), 436 draw calls, 539,096 primitives, 94.5 MB |

- **Main scene** (`tools/benchmark.gd`, 17 building instances, 1600x900, 120 frames):
  - Low 18.59 ms (53.8 FPS), Medium 19.05 ms (52.5 FPS), High 17.58 ms (56.9 FPS), Ultra 18.01 ms (55.5 FPS).
  - Draw calls 1078–1081 (S0: 1351–1354, −20%), primitives ~576k (S0: ~679k, −15%), static memory 106.9 MB (S0: 92.4 MB, +14.5 MB from the extra material files and LOD1 meshes).
- **Look check:** screenshots inspected. Colours stay coherent, timber/plaster/stone/roof separation is preserved and bump detail is intact. The church roof now shows its intended slate colour (before the merge, all buildings shared one `MH_tile.tres`, so the church took a red-roof shade from another building).
- **Import path:** `BLD_House_L2.glb` (and every curated building) imports through `res://tools/medieval_post_import.gd` with materials saved under `res://materials/`.

## Not verified

- Owner approval of the look (the S1 gate).
- Frame times on hardware other than this GTX 950M machine.
- LOD pop-in in motion (screenshots show view 34 and view 90; no video capture).

## Docs touched

- `docs/PROGRESS.md` updated (file created in S0 with explicit owner approval; New_Roadmap §0.7 requires keeping it current). No other file in `docs/` was changed.

## Open items / Next steps

- Owner decision: approve the S1 look and the recorded frame times (gate).
- S2 gate confirmation: decide on a central event bus (or keep per-manager signals) and the save-migration policy; add a single save → load → save equality gate test if wanted.
- Next after S1: S6 first playable (services: church/school/healer effects, literacy/knowledge/religiousness drift, 50-person goal, 30-minute owner playtest) — or continue S2/S5 evidence first.
- Consider the same material budget (10) for characters later; currently characters keep 11–15 materials.
