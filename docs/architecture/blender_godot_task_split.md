# Blender and Godot task split

| Task | Blender | Godot |
|---|---|---|
| Model shapes, proportions, pivots | Owns | — |
| Base colour, roughness, metallic | Owns | Uses as imported |
| Surface detail (bumps, grain) | Sets strength and scale | Builds it with triplanar noise |
| Skeletons and animation clips | Owns | Plays and blends them |
| Damage and upgrade variants | Models them | Swaps them by game state |
| Terrain, forests, object placement | Preview only | Owns |
| Crops, grass, repeated trees | One plant per growth stage | Places copies with MultiMesh |
| Lights, sky, weather, water, effects | — | Owns |
| LOD, culling, collision, navigation | Simplified meshes if needed | Owns |
| Game rules, simulation, UI | — | Owns |

## Hand-off rules

| Item | Rule |
|---|---|
| Format | GLB |
| Scale | 1 unit = 1 m |
| Transforms | Applied before export |
| Pivot | On the ground at the plot centre |
| Building names | `BLD_<Type>_L<level>` |
| Farm names | Add crop and stage |
| Leave out | Ground plate, camera and lights |
| Godot import script | `medieval_post_import.gd` |
| Not built yet | Single-plant crop export; the script still exports whole farm fields |
