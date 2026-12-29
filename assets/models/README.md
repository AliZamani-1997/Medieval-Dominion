# assets/models

GLB models imported by Godot, exported from the Blender generators in `tools/blender/`.

## Contents

- `BLD_House_L1.glb`, `BLD_House_L2.glb`, `BLD_House_L3.glb` — houses, levels 1–3.
- `BLD_Sawmill_L1.glb` … `BLD_Sawmill_L3.glb` — sawmill, levels 1–3.
- `BLD_Stonecutter_L1.glb` … `BLD_Stonecutter_L3.glb` — stonecutter, levels 1–3.
- `VEG_Crop_<Crop>_S<stage>.glb` — one plant per crop (Wheat, Carrot, Cabbage, Pumpkin, Onion, Lettuce, Tomato) and growth stage 0–4, for MultiMesh placement in Godot.

## Export

```
blender -b --factory-startup -P tools/blender/medieval_export.py -- <folder>
```

- Default exports buildings plus single crop plants (44 GLBs, about 19 MB total). Pass `--fields` to also export whole farm fields (testing only).
- Materials with the same base name are merged (`MH_Stone_*` shades collapse into `MH_Stone`), and buildings are decimated to the Design Decisions triangle budgets (19k / 31k / 58k for levels 1–3).
- Full batch output stays in `export/models/` (git-ignored); this folder holds the curated set used by the project.
