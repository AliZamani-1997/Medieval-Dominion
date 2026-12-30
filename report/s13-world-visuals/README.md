# S13 — World and visuals: procedural terrain region, day cycle, animated water, benchmark scenes

**Date:** 2026-12-30
**Status:** Mostly done — terrain, chunked MultiMesh vegetation, day cycle, water shader and the seven Graphics §17 benchmark scenes are built, tested and measured; attachable equipment visuals and target-hardware confirmation remain open
**Roadmap:** `docs/roadmap/New_Roadmap.md` S13 (World and visuals, includes M05); `docs/architecture/Graphics.md` §9.3, §10–§12, §17
**Reported as:** `Stage: S13 — world and visuals (terrain region, day cycle, water, benchmarks)`

## Requested

The owner asked to review the roadmap from the start, tick what is done and what is not, and continue in order. The audit (`report/roadmap-audit/README.md`) shows S0–S12 done and S13 as the next unfinished stage.

## Done

- **Procedural terrain region** (`scripts/world/terrain_region.gd`, `TerrainRegion`):
  - Deterministic heightmap terrain (FastNoiseLite, seeded) covering 256 m × 256 m, split into 4 × 4 chunks of 64 m; each chunk is one 33 × 33 vertex mesh (2 m cells, ~33k triangles total) with computed normals and vertex colours (grass white = season tint, rock on steep/high ground, sand around the lake shore).
  - **Village plateau**: exactly y = 0 inside radius 66 m, so every existing placement (8 main buildings, 9 extra town buildings, 7 crop plots, pond, village roads and the 62 m tree ring) stays flat; hills blend in from 66 m to 94 m (up to ~7 m high).
  - **Road corridors**: two region road paths continue the village roads east and west; terrain is cut flat (3 m, blended to 8 m) along them and road strips are drawn on top.
  - **Lake basin** at (86, 18): cut 3.6 m deep with an animated water disc at y = −1.35 (`LakeWater`).
  - **Edge falloff + far ground strips**: hills fall back to y = 0 at the map boundary and four far-ground strips outside the map fill the horizon.
  - **Vegetation**: per-chunk MultiMesh trees (10 per chunk at High, three variants by chunk) and rocks (2 per chunk), planted only on hills outside the plateau/lake/road corridors with visibility ranges; quality factors Low/Medium/High/Ultra = 0.25/0.5/0.8/1.0 (trees) and 0.3/0.6/0.9/1.0 (rocks); `set_ground_tint()` receives the season/wetness tint from the world decor.
- **Visual day cycle** (`scripts/world/day_cycle.gd`, `DayCycle`): keyframed sun elevation and azimuth, light colour and energy, ambient energy and fog tint over the representative day (0–180 s): dawn 0–20 s, day 20–140 s, evening 140–160 s, night 160–180 s. It scales the weather base values (`WeatherController.profile()` sun/ambient/fog) instead of overriding them and is driven by `time_controller.season_elapsed`, so pause and time scale are respected and it never touches simulation state.
- **Animated water** (`shaders/water.gdshader`, `scripts/world/water_material.gd`, `WaterMaterial`): spatial shader with vertex waves and a moving ripple pattern between deep and shallow colours; shared by the village pond (`WorldDecor._build_pond` now uses `WaterMaterial.make()`) and the region lake (own wave speed).
- **Main scene wiring** (`scripts/main.gd`, `scripts/world/world_decor.gd`): the flat `Ground` plane is replaced by `TerrainRegion` (named "TerrainRegion"); `DayCycle` is created with the environment and sun and applied every frame; `WorldDecor` finds the terrain region and forwards the season tint (`apply_weather`) and quality preset (`apply_quality`) to it.
- **Benchmark scenes** (`tools/benchmark_scenes.gd`): builds the seven Graphics §17 scenes and measures average frame time, 1% low (p99), max, FPS, draw calls, rendered objects, primitives and static memory:
  1. `open_terrain` — terrain region at the maximum view (100) with long viewing distance.
  2. `dense_forest` — flat ground with 3 MultiMesh tree variants, 24/48/72/96 trees per variant by quality (72–288 trees), visible at all presets.
  3. `small_village` — terrain region + the 8 village buildings + 3 crop plots + world decor.
  4. `large_settlement` — 40 curated buildings on an 8 × 5 grid + world decor.
  5. `military_formation` — 48 soldiers (32 infantry + 16 militia) in ranks.
  6. `active_battlefield` — 32 soldiers, 2 buildings, 4 fire and 4 smoke particle emitters, 24 projectiles.
  7. `mixed_scene` — terrain region, 12 buildings, 8 civilians, 7 animals, 2 crop plots, world decor.
- **Tests**: `tests/test_s13_world.gd` (73 checks) registered in `tests/run_all.gd`: terrain determinism and seed difference, 16 chunks of 33 × 33 vertices, flat plateau at all 31 placement points and the 62 m ring, hills, lake depth and water material, flat road corridors, boundary falloff, vegetation counts and quality scaling, visibility ranges, season tint; day cycle phases, energy/colour/elevation progression, weather-base scaling, pause safety; water shader and material; main-scene integration (terrain replaces Ground, DayCycle drives the sun, decor finds the terrain, pond uses the shader, clock drives the phase); all seven benchmark scene builders (tree counts, building/civilian/animal/soldier/particle/projectile counts).
- **Screenshot**: `screenshots/s13_terrain_region.png` — main scene at view 64: the village on its flat plateau, hills with region trees and rocks, the region road running east through the hills, the pond and the lake at the edge, warm dawn light from the day cycle.
- **Docs kept current:** `docs/PROGRESS.md` (with the ticked roadmap checklist), `scripts/world/README.md`, `shaders/README.md`, `tools/README.md`, `tests/README.md`, `screenshots/README.md`, `report/README.md`, project memory.

## Benchmark results (dev machine, 1600×900, quality High unless noted, 120 frames)

Measured with `tools/benchmark_scenes.gd -- all 120 2` on the development machine (AMD Radeon R7 350 through ANGLE/OpenGL ES 3.0 — below the GTX 950M target class):

| # | Scene | avg ms | 1% low ms | max ms | FPS | Draw calls | Primitives | Memory MB |
|---|---|---|---|---|---|---|---|---|
| 1 | open_terrain | 21.51 | 22.54 | 22.80 | 46.5 | 319 | 224,806 | 59.5 |
| 2 | dense_forest (High, 216 trees) | 50.41 | 50.77 | 50.79 | 19.8 | 84 | 88,143 | 59.1 |
| 2 | dense_forest (Low, 72 trees) | 24.51 | 24.76 | 24.81 | 40.8 | 76 | 64,881 | 59.1 |
| 3 | small_village | 31.09 | 32.10 | 32.25 | 32.2 | 665 | 657,495 | 90.4 |
| 4 | large_settlement | 30.14 | 31.52 | 31.64 | 33.2 | 1,193 | 1,000,219 | 98.1 |
| 5 | military_formation | 21.09 | 24.57 | 24.96 | 47.4 | 4,139 | 130,226 | 68.5 |
| 6 | active_battlefield | 23.37 | 37.59 | 38.67 | 42.8 | 3,104 | 135,598 | 72.8 |
| 7 | mixed_scene | 33.56 | 34.39 | 34.39 | 29.8 | 1,680 | 788,288 | 96.2 |

- **Gate status:** 5 of 7 scenes hold 30 FPS or better at High on this dev GPU; `mixed_scene` is at 29.8 FPS (borderline) and `dense_forest` needs Low (40.8 FPS) at High tree density. The dense forest is bound by the tree models (5–8 surfaces, triplanar normal maps, 3.5k–13k triangles each, shadow pass). The full main scene (`tools/benchmark.gd -- 2 120`) is 81.4 ms (12.3 FPS) at High, 67.7 ms at Medium and 66.8 ms at Low — CPU-bound by the simulation/HUD/animation layer, 1,109–1,123 draw calls (M06 measured 70 ms and 1,405–1,497 draw calls on the same machine). **Target-hardware (GTX 950M-class) confirmation of the gate is the owner's**; on this dev machine the gate is not met for the full main scene, as already recorded in M06.

## Not verified

- Benchmark numbers are from the development GPU, not the target hardware; no owner playtest of the terrain, day cycle or water look.
- No collision or navigation geometry for the terrain (visual only; navigation region bake still to come).
- Single 256 m region; there is no multi-region streaming (Graphics §9.3 chunk ownership is per chunk inside the one region).
- Attachable equipment visuals are not built: characters remain single GLBs with clips, there are no separate weapon/shield/armour meshes to attach.
- The orthographic camera's near plane still clips the ground when zoomed out beyond about view 85 (pre-existing, measured on the flat ground before S13); the S13 screenshot is taken at view 64.

## Changed files

- New: `scripts/world/terrain_region.gd`, `scripts/world/day_cycle.gd`, `scripts/world/water_material.gd`, `shaders/water.gdshader`, `shaders/README.md`, `tools/benchmark_scenes.gd`, `tests/test_s13_world.gd`, `tests/test_s13_world.gd.uid`, `report/s13-world-visuals/README.md`, `report/roadmap-audit/README.md`, `screenshots/s13_terrain_region.png`.
- Modified: `scripts/main.gd`, `scripts/world/world_decor.gd`, `scripts/world/README.md`, `scripts/README.md`, `tools/README.md`, `tests/run_all.gd`, `tests/README.md`, `screenshots/README.md`, `report/README.md`, `docs/PROGRESS.md` (owner-approved progress file), project memory.

## Decisions taken (recorded in docs/PROGRESS.md)

- The terrain is a single deterministic 256 m region of 4 × 4 chunks with a flat 66 m village plateau, so every existing placement, crop plot, pond, road and tree ring stays at y = 0 and the simulation is untouched.
- The day cycle only scales the weather base values (sun/ambient/fog) and follows `season_elapsed`; it is visual only and pause/time scale safe.
- Water is one shared spatial shader (`shaders/water.gdshader`) wrapped by `WaterMaterial` for the pond and the lake.
- Benchmark scenes are built by `tools/benchmark_scenes.gd` (static `build_scene(index, quality)`) and measured with the real renderer; the dense forest density is per-variant counts [24, 48, 72, 96] by quality so the scene is a realistic dense stand rather than an extreme stress test.

## Decisions I need from the owner

- Confirm the S13 benchmark gate on the target hardware (GTX 950M class) and decide whether the dense forest and mixed scenes must hold 30 FPS at High on the dev machine too.
- Next stage in order: S14 (menus/settings/tutorial, balance passes with playtests, long-run/large-village/save-migration tests, export builds), or the remaining S13 item (attachable equipment visuals) first.
