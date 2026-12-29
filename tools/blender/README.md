# tools/blender

Blender Python generators for every 3D item in Medieval Dominion, plus the batch GLB export.

## Contents

- `medieval_export.py` — batch export to GLB: buildings (`BLD_*`), single crop plants (`VEG_Crop_*`); optional `--fields` for whole farm fields. Merges same-base materials, decimates buildings to triangle budgets.
- `medieval_character_export.py` — batch export of the M08 character set (`CHR_*`): male/female/child civilians, job models with tools, soldier and militia bases; reuses `medieval_character.py`, bakes only the needed clips (`idle`, `walk`, work/guard) and decimates to a game-ready budget. Optional `--only <name>`.
- `medieval_town.py` — town building generators (three levels each): builder yard, guard post/watchtower/keep, mill, bakery, smithy, school, healer, church, market; registered with `mc.register_building`.
- `medieval_town_export.py` — batch export of the nine town building types × 3 levels as `BLD_<Type>_L<level>.glb` via the shared mesh export helper (merge materials, decimate to level budgets). Optional `--only <Type>`.
- `medieval_world_export.py` — batch export of M05/M06 world props: trees (`VEG_Tree_Oak_A`, `VEG_Tree_Pine_A`, `VEG_Tree_Birch_A`) and skinned animals (`CHR_Animal_Deer/Boar/Rabbit/Wolf/Cow/Sheep/Chicken_A`) with all clips. Optional `--only <name>`.
- `medieval_common.py` — shared `Builder` helpers, `clear_all`, timber/iron helpers, building registration.
- `medieval_house.py` — house levels 1–3, roofs, `Builder` core (materials, walls, roofs, doors, windows).
- `medieval_farm.py` — farm fields, crops (7), growth stages (5), levels (3).
- `medieval_sawmill.py` — sawmill building levels 1–3.
- `medieval_stonecutter.py` — stonecutter building levels 1–3.
- `medieval_resource.py` — shared resource generator core (Full / Half used / Depleted) and GLB export.
- `medieval_gold_mine.py`, `medieval_iron_mine.py`, `medieval_stone_mine.py` — ore mines and quarry.
- `medieval_raw_materials.py` — clay pit, reed bed, coal mine.
- `medieval_tree.py` — tree species, growth levels, chopping states, wind animation, GLB export.
- `medieval_food_plants.py` — berry bushes, mushrooms, fruit trees, herbs.
- `medieval_character.py` — rigged character creator with clothing and weapons; `build(..., clips=[...])` can bake a chosen subset of clips for export.
- `medieval_villagers.py` — villager characters.
- `medieval_animals.py` — 18 skinned, animated animal species (attack/die/eat/idle/run/walk clips); `medieval_world_export.py` exports the curated subset.
- `medieval_terrain.py` — preview world (terrain, roads, forest, village sites, animals).

## Conventions

- See the `medieval-blender-assets` skill: reuse existing generators, keep category layout (`characters/`, `buildings/`, `natural_resources/`, `world/`, `pipeline/`, `wanted/`), and request missing items through `wanted/<item>.md`.
- Asset names follow `medieval-naming-conventions` (`BLD_<Type>_L<level>`, `VEG_Crop_<Crop>_S<stage>`).
