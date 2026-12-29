# scripts/world

M06 environment layer (visual only): extra town buildings, forest, grass, rocks, pond, roads, weather effects and quality presets.

## Contents

- `world_decor.gd` — `WorldDecor` (`Node3D`): places the nine town buildings (church, school, healer, market, smithy, builder yard, guard keep, mill, bakery), road strips, pond, rocks, a MultiMesh forest ring and grass (per-instance transforms, visibility ranges), a snow-cover plane, CPU rain/snow particles, applies weather modifiers to the environment/sun/ground and quality presets (Low/Medium/High/Ultra: shadow distance, tree/grass counts, particle multiplier).

## Conventions

- Visual code never changes simulation results; weather state comes from `WeatherController` and quality from `GameSettings.graphics_quality`.
- Everything heavy is a `MultiMeshInstance3D` with `visibility_range_end`; new decorations must respect the reserved building/field/pond spots.
