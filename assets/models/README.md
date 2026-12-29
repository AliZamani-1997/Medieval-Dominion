# assets/models

GLB models imported by Godot, exported from the Blender generators in `tools/blender/`.

## Contents

- `BLD_*_LOD1.glb` — reduced distant-view proxy for each curated building (about a quarter of the triangles, 4 materials); `StageBuilder` shows it past 80 m from the camera.
- `BLD_House_L1.glb`, `BLD_House_L2.glb`, `BLD_House_L3.glb` — houses, levels 1–3.
- `BLD_Sawmill_L1.glb` … `BLD_Sawmill_L3.glb` — sawmill, levels 1–3.
- `BLD_Stonecutter_L1.glb` … `BLD_Stonecutter_L3.glb` — stonecutter, levels 1–3.
- `VEG_Crop_<Crop>_S<stage>.glb` — one plant per crop (Wheat, Carrot, Cabbage, Pumpkin, Onion, Lettuce, Tomato) and growth stage 0–4, for MultiMesh placement in Godot.
- `CHR_Civilian_Male_A.glb`, `CHR_Civilian_Female_A.glb`, `CHR_Civilian_Child_A.glb` — generic villagers (idle, walk).
- `CHR_Civilian_Farmer_A.glb` (hoe), `CHR_Civilian_Woodcutter_A.glb` (chop), `CHR_Civilian_Quarryman_A.glb` (mine), `CHR_Civilian_Builder_A.glb` (smith), `CHR_Civilian_Guard_A.glb` (guard) — job models with their tools and work clips.
- `CHR_Soldier_Infantry_Base.glb` (guard, thrust) and `CHR_Militia_Spear_Base.glb` (guard) — military service models.
- Town buildings (M06, curated level each): `BLD_Church_L2.glb`, `BLD_School_L1.glb`, `BLD_Healer_L1.glb`, `BLD_Market_L2.glb`, `BLD_Smithy_L1.glb`, `BLD_Builder_L1.glb`, `BLD_Guard_L2.glb` (keep), `BLD_Mill_L2.glb`, `BLD_Bakery_L1.glb`.
- Trees (M06): `VEG_Tree_Oak_A.glb`, `VEG_Tree_Pine_A.glb`, `VEG_Tree_Birch_A.glb` (9k–12k triangles, MultiMesh forest ring).
- Animals (M05): `CHR_Animal_Deer_A.glb`, `CHR_Animal_Boar_A.glb`, `CHR_Animal_Rabbit_A.glb`, `CHR_Animal_Wolf_A.glb`, `CHR_Animal_Cow_A.glb`, `CHR_Animal_Sheep_A.glb`, `CHR_Animal_Chicken_A.glb` (attack/die/eat/idle/run/walk clips).

## Export

```
blender -b --factory-startup -P tools/blender/medieval_export.py -- <folder>
blender -b --factory-startup -P tools/blender/medieval_character_export.py -- <folder>
blender -b --factory-startup -P tools/blender/medieval_town_export.py -- <folder>
blender -b --factory-startup -P tools/blender/medieval_world_export.py -- <folder>
```

- `medieval_export.py` default exports buildings plus single crop plants (53 GLBs with the LOD1 proxies, about 24 MB total). Pass `--fields` to also export whole farm fields (testing only). Same-base materials are merged, then the closest remaining shades are clustered until a building uses 10 or fewer materials (colours averaged by face count, name `<Prefix>_<Type>_<hex>`); buildings are decimated to the Design Decisions triangle budgets (19k / 31k / 58k for levels 1–3) and a `_LOD1.glb` proxy (25% triangles, 4 materials) is written next to each building.
- `medieval_character_export.py` exports the 10 character GLBs (about 6.4 MB total): 18.8k–23.2k triangles, 11–15 materials each, with `idle`/`walk` and the work or guard clip on NLA tracks (`<clip>-loop` becomes a looping Godot animation). `--only <name>` exports a single model.
- `medieval_town_export.py` exports the nine town building types × 3 levels (27 buildings + 27 LOD1 proxies in `export/models/`); the project curates one level per type here. L1 13.7k–19k triangles, L2 20k–31k, L3 40k–58k, 9–10 materials each, LOD1 4 materials.
- `medieval_world_export.py` exports 3 trees and 7 animals (about 8 MB); animals carry 6 clips each.
- Full batch output stays in `export/` (git-ignored); this folder holds the curated set used by the project.
