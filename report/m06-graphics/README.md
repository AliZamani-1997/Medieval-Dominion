# M06 — Graphics, presentation and performance

**Date:** 2026-12-29
**Status:** Partially completed (environment prototype, weather visuals, quality presets, MultiMesh and distance updates done; frame-time gate not met on the dev machine)

## Requested

Complete our own roadmap (`docs/roadmap/Roadmap.md`): this report covers **M06 — Graphics, presentation and performance**, using the newly added `tools/blender/medieval_town.py` generator for the settlement.

## Done

- **Town building export (reuses `medieval_town.py`):** `tools/blender/medieval_town_export.py` exports 9 types × 3 levels (27 GLBs, 57 MB in git-ignored `export/models/`): Builder yard, Guard post/watchtower/keep, Mill, Bakery, Smithy, School, Healer, Church, Market (L1 13.7k–19k triangles / 9–24 materials, L2 20k–31k / 13–28, L3 40k–58k / 15–27). Curated levels copied to `assets/models/`: `BLD_Church_L2`, `BLD_School_L1`, `BLD_Healer_L1`, `BLD_Market_L2`, `BLD_Smithy_L1`, `BLD_Builder_L1`, `BLD_Guard_L2`, `BLD_Mill_L2`, `BLD_Bakery_L1`.
- **World props export:** `tools/blender/medieval_world_export.py` exports 3 trees (`VEG_Tree_Oak_A`, `VEG_Tree_Pine_A`, `VEG_Tree_Birch_A`; 9k–12k triangles after decimation) and 7 skinned animals (`CHR_Animal_*`; 7.5k–23k triangles, 6 clips each).
- **Environment prototype** (`scripts/world/world_decor.gd`): nine town buildings placed around the village, roads, pond (water material + rim), rocks, MultiMesh forest ring (3 variants, visibility range 130 m), MultiMesh grass tufts (visibility range 90 m), snow-cover plane, CPU rain and snow particles; all placements avoid houses, fields and the pond.
- **Lighting, atmosphere and weather visuals:** depth fog density/colour, sun energy and ambient energy follow the weather profile; ground colour follows season and wetness; snow cover accumulates and melts; rain/snow particle emission and amount follow the weather and quality preset.
- **Quality presets:** `GameSettings.graphics_quality` (Low/Medium/High/Ultra) persisted in `user://settings.cfg` and selectable in the Settings card; applies shadow toggle/distance (off / 80 / 110 / 140 m), tree counts (14/28/44/60), grass counts (0/250/500/800), particle multipliers (0.4/0.7/1.0/1.25).
- **Character and animal visuals:** M08 character bodies remain (10 GLBs with shared clips); animals use the new skinned GLBs; worker and animal updates are distance-throttled from the camera focus; visual managers follow pause and time scale.
- **Optimisation:** MultiMesh instancing for trees and grass, `visibility_range_end` on decorations/particles, shadow distance tuning per preset, distance-throttled worker/animal updates, one shared material library (`materials/`, 115 materials).
- **Benchmark tool:** `tools/benchmark.gd` (real renderer, uncapped vsync, configurable quality/frames).
- **Screenshots:** `screenshots/main_m06_village.png` (clear summer settlement overview), `screenshots/main_m06_weather.png` (snowstorm with snow cover and fog), `screenshots/main_m06_challenges.png`.

## Verification

- All nine headless suites pass: society 315, family 100, economy 90, military 421, ui 117, visuals 109, animals 69, weather 23, challenges 85 (total 1329 checks, 0 failures).
- Main scene runs headless cleanly (`--quit-after 10`).
- Benchmark (Godot 4.8, OpenGL 3 / ANGLE on the dev machine's AMD Radeon R7 350, 1600x900, 150 frames, vsync off):
  - Low: avg 71.04 ms (14.1 FPS), draw calls 1405, primitives 708,475, static memory 92.3 MB
  - Medium: avg 71.27 ms (14.0 FPS), draw calls 1408, primitives 709,747
  - High: avg 70.13 ms (14.3 FPS), draw calls 1497, primitives 732,986
  - Ultra: avg 74.50 ms (13.4 FPS), draw calls 1497, primitives 732,986
- **Gate status:** the M06 exit gate (30 FPS or better on GTX 950M-class hardware across the benchmark scenes) is **not met** on the dev machine, and the 7 benchmark scenes from Graphics §17 are not yet built. The main cost is draw calls (~1400–1500) from many multi-material buildings, characters and animals; the R7 350 is also below the target class.

## Docs touched

- None. (`docs/` was read only.)

## Open items / Next steps

- Draw-call reduction (S1/S13): merge building materials to ≤10 per building, batch static meshes per material or per region, add LOD meshes for buildings/characters/animals, split distant decoration into coarser variants.
- Benchmark scenes: open terrain, dense forest, small village, large settlement, military formation, active battlefield, mixed scene; measure on GTX 950M-class hardware.
- Attachable equipment meshes on character skeletons (weapons/armour are currently baked into the character models).
- Fire/smoke effects, day/night cycle, water animation/shaders, weather wetness on building materials.
- New roadmap alignment: S1 asset pipeline slice (≤10 materials, LOD/collision/navigation), S13 world/visuals, S14 release quality remain after S6/S8/S9/S12.
