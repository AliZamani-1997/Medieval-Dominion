---
name: medieval-blender-assets
description: "Authoritative 3D asset workflow for the Medieval Dominion Godot 4 project. Load this whenever planning, creating, checking, extending, or exporting any 3D item (characters, villagers, animals, buildings, farms, crops, trees, natural resources, equipment, variants, animations, or GLB files), deciding whether Blender or Godot owns a task, or answering whether an asset already exists in this repository. Enforces reuse of tools/blender/, category separation, and the wanted Markdown request workflow for missing Blender-owned assets."
agent_created: true
---

# Medieval Dominion — Blender 3D Asset Workflow

## Non-negotiable rules

1. **All 3D items are made in Blender** (Blender 5.3 per `Config`). Godot 4.8 only imports, places, shades, animates, and simulates them.
2. **Always reuse `tools/blender/` first.** Before proposing, writing, or requesting any 3D item, scan the entire `tools/blender/` tree for an existing generator that already covers it, including its variants and states. Never create a duplicate generator for something already present.
3. **`docs/architecture/blender_godot_task_split.md` is the single source of truth** for what Blender owns versus what Godot owns. Read it before deciding where a task belongs.
4. **Missing Blender-owned items go to `wanted/`.** If a required 3D item is not in `tools/blender/` and Blender owns it, create one Markdown file per item in `tools/blender/wanted/` using `references/wanted-template.md`, so the user can author it. Do not write the Blender generator or the asset yourself for a wanted item.
5. **Keep `tools/blender/` separated by category** (characters, buildings, natural resources, world, pipeline, wanted). Existing imports rely on `medieval_*` module names and the `bpy.data.texts` fallback — preserve those when moving or extending scripts.

## Category layout (canonical)

| Category folder | Purpose | Scripts |
| --- | --- | --- |
| `characters/` | People, soldiers, civilians, animals | `medieval_character.py`, `medieval_villagers.py`, `medieval_animals.py` |
| `buildings/` | Houses, production buildings, shared builders, farms | `medieval_house.py`, `medieval_common.py`, `medieval_sawmill.py`, `medieval_stonecutter.py`, `medieval_farm.py` |
| `natural_resources/` | Mines, raw materials, trees, food plants, shared resource core | `medieval_resource.py`, `medieval_gold_mine.py`, `medieval_iron_mine.py`, `medieval_stone_mine.py`, `medieval_raw_materials.py`, `medieval_tree.py`, `medieval_food_plants.py` |
| `world/` | Terrain preview only (Godot owns runtime placement) | `medieval_terrain.py` |
| `pipeline/` | Batch GLB export | `medieval_export.py` |
| `wanted/` | One `.md` request per missing Blender-owned item | Created on demand |

Scripts may currently sit flat in `tools/blender/`; the table above is the intended categorization. Always scan both root and subfolders.

## Current generator catalog (rescan `tools/blender/` before every decision)

| Script | Covers |
| --- | --- |
| `medieval_character.py` | Rigged medieval character creator, skin/hair/clothing, weapons, static poses |
| `medieval_villagers.py` | Villager characters |
| `medieval_animals.py` | Sculpted, painted, skinned, animated animals (18 species), GLB with actions |
| `medieval_house.py` | Houses / manor / cottage / hut, upgrade levels, roof colours |
| `medieval_common.py` | Shared `Builder`, procedural materials, ground, stage light |
| `medieval_farm.py` | Farm fields, crop levels and growth stages |
| `medieval_sawmill.py` | Sawmill building |
| `medieval_stonecutter.py` | Stonecutter building |
| `medieval_resource.py` | Shared resource generator core, Full / Half used / Depleted, GLB export |
| `medieval_gold_mine.py` | Gold mine |
| `medieval_iron_mine.py` | Iron mine |
| `medieval_stone_mine.py` | Stone quarry |
| `medieval_raw_materials.py` | Clay pit, reed bed, coal mine |
| `medieval_tree.py` | Tree species, growth levels, chopping states, wind animation, GLB export |
| `medieval_food_plants.py` | Individual food plants |
| `medieval_terrain.py` | Preview world: terrain, roads, forest, village sites, animals |
| `medieval_town.py` | Town buildings: builder yard, guard post/watchtower/keep, mill, bakery, smithy, school, healer, church, market (3 levels each) |
| `medieval_export.py` | Batch GLB export of houses, sawmill, stonecutter, single crop plants and `_LOD1` proxies; material collapse to 10 or fewer per building |
| `medieval_town_export.py` | Batch export of the nine town building types × 3 levels with the same material collapse and LOD1 proxies |
| `medieval_character_export.py` | Curated M08 character set (`CHR_*`) with `idle`/`walk` and work/guard clips |
| `medieval_world_export.py` | Curated trees (`VEG_Tree_*`) and skinned animals (`CHR_Animal_*`) |

## Blender vs Godot ownership (summary of `docs/architecture/blender_godot_task_split.md`)

| Task | Blender | Godot |
| --- | --- | --- |
| Model shapes, proportions, pivots | Owns | — |
| Base colour, roughness, metallic | Owns | Uses as imported |
| Surface detail (bumps, grain) | Sets strength and scale | Builds with triplanar noise |
| Skeletons and animation clips | Owns | Plays and blends |
| Damage and upgrade variants | Models | Swaps by game state |
| Terrain, forests, object placement | Preview only | Owns |
| Crops, grass, repeated trees | One plant per growth stage | Places copies with MultiMesh |
| Lights, sky, weather, water, effects | — | Owns |
| LOD, culling, collision, navigation | Simplified meshes if needed | Owns |
| Game rules, simulation, UI | — | Owns |

**Hand-off rules:** GLB format; 1 unit = 1 m; transforms applied before export; pivot on the ground at plot centre; buildings named `BLD_<Type>_L<level>`; farm names add crop and stage; leave out ground plate, camera and lights; Godot post-import script is `godot_tools/medieval_post_import.gd`. Buildings carry 10 or fewer materials (near-identical shades clustered, averaged shade hex in the material name `<Prefix>_<Type>_<hex>`) and a reduced `<name>_LOD1.glb` proxy (25% triangles, 4 materials) next to the full model; single crop plants are exported as `VEG_Crop_<Crop>_S<stage>` for MultiMesh placement (whole farm fields only with `--fields`, testing only).

## Decision workflow

1. Read `docs/architecture/blender_godot_task_split.md` and any relevant `docs/rules/` file for the item's gameplay states.
2. Scan `tools/blender/` (root and all category subfolders) for an existing generator covering the item, including required variants, levels, or states.
3. **Covered** → reuse and extend that generator. Keep naming, pivot, scale, and export rules consistent with the rest of the folder.
4. **Blender-owned but absent** → create `tools/blender/wanted/<item_name>.md` from `references/wanted-template.md`, report it to the user, and stop. Do not author the Blender script, `.blend`, or GLB for a wanted item.
5. **Godot-owned** → do not create a Blender script or a wanted file; route the work to the Godot side.

## Wanted file rules

- One Markdown file per missing item, named after the item (for example `tools/blender/wanted/castle_gate.md`).
- Include everything in `references/wanted-template.md`: category, exact asset name, dimensions, pivot, variants/states, material and animation needs, GLB output name, and links to the relevant rule/architecture docs.
- Never bundle unrelated items in one request file, and never turn a wanted request into an auto-generated Blender implementation.
