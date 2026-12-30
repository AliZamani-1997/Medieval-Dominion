# scripts/world

Environment layer (visual only): S13 procedural terrain region, day cycle and water material, plus the M06 decor (extra town buildings, forest, grass, rocks, pond, roads, weather effects and quality presets).

## Contents

- `world_decor.gd` — `WorldDecor` (`Node3D`): places the nine town buildings (church, school, healer, market, smithy, builder yard, guard keep, mill, bakery), road strips, pond (S13 animated `WaterMaterial`), rocks, a MultiMesh forest ring and grass (per-instance transforms, visibility ranges), a snow-cover plane, CPU rain/snow particles, applies weather modifiers to the environment/sun/ground and quality presets (Low/Medium/High/Ultra: shadow distance, tree/grass counts, particle multiplier); forwards the season tint and quality preset to `TerrainRegion` when the scene has one.
- `terrain_region.gd` — `TerrainRegion` (`Node3D`, S13): deterministic 256 m heightmap terrain in 4 × 4 chunks (33 × 33 vertices each), flat village plateau (radius 66 m), road corridors cut through the hills, lake basin with a water disc, edge falloff with far-ground strips, per-chunk MultiMesh trees and rocks scaled by quality, `height_at()`, `set_ground_tint()`, `apply_quality()`.
- `day_cycle.gd` — `DayCycle` (`Node`, S13): visual day cycle keyed to `season_elapsed` (dawn 0–20 s, day 20–140 s, evening 140–160 s, night 160–180 s) — sun elevation/azimuth, light colour and energy, ambient energy and fog tint on top of the weather base values; pause and time-scale safe, visual only.
- `water_material.gd` — `WaterMaterial` (`RefCounted`, S13): builds the shared `ShaderMaterial` from `res://shaders/water.gdshader` for the village pond and the region lake.

## Conventions

- Visual code never changes simulation results; weather state comes from `WeatherController` and quality from `GameSettings.graphics_quality`.
- Everything heavy is a `MultiMeshInstance3D` with `visibility_range_end`; new decorations must respect the reserved building/field/pond spots.
