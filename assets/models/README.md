# assets/models

GLB models imported by Godot, exported from the Blender generators in `tools/blender/`.

## Contents

- `BLD_House_L1.glb`, `BLD_House_L2.glb`, `BLD_House_L3.glb` — houses, levels 1–3.
- `BLD_Sawmill_L1.glb` … `BLD_Sawmill_L3.glb` — sawmill, levels 1–3.
- `BLD_Stonecutter_L1.glb` … `BLD_Stonecutter_L3.glb` — stonecutter, levels 1–3.
- `VEG_Crop_<Crop>_S<stage>.glb` — one plant per crop (Wheat, Carrot, Cabbage, Pumpkin, Onion, Lettuce, Tomato) and growth stage 0–4, for MultiMesh placement in Godot.
- `CHR_Civilian_Male_A.glb`, `CHR_Civilian_Female_A.glb`, `CHR_Civilian_Child_A.glb` — generic villagers (idle, walk).
- `CHR_Civilian_Farmer_A.glb` (hoe), `CHR_Civilian_Woodcutter_A.glb` (chop), `CHR_Civilian_Quarryman_A.glb` (mine), `CHR_Civilian_Builder_A.glb` (smith), `CHR_Civilian_Guard_A.glb` (guard) — job models with their tools and work clips.
- `CHR_Soldier_Infantry_Base.glb` (guard, thrust) and `CHR_Militia_Spear_Base.glb` (guard) — military service models.

## Export

```
blender -b --factory-startup -P tools/blender/medieval_export.py -- <folder>
blender -b --factory-startup -P tools/blender/medieval_character_export.py -- <folder>
```

- `medieval_export.py` default exports buildings plus single crop plants (44 GLBs, about 19 MB total). Pass `--fields` to also export whole farm fields (testing only). Materials with the same base name are merged and buildings are decimated to the Design Decisions triangle budgets (19k / 31k / 58k for levels 1–3).
- `medieval_character_export.py` exports the 10 character GLBs (about 6.4 MB total): 18.8k–23.2k triangles, 11–15 materials each, with `idle`/`walk` and the work or guard clip on NLA tracks (`<clip>-loop` becomes a looping Godot animation). `--only <name>` exports a single model.
- Full batch output stays in `export/` (git-ignored); this folder holds the curated set used by the project.
