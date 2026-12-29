# assets/models

GLB models imported by Godot (initial M00 subset of the Blender export).

## Contents

- `BLD_House_L1.glb`, `BLD_House_L2.glb`, `BLD_House_L3.glb` — houses, levels 1–3.
- `BLD_Sawmill_L1.glb` — sawmill, level 1.
- `BLD_Stonecutter_L1.glb` — stonecutter, level 1.
- `BLD_Farm_Wheat_L1_S3.glb`, `BLD_Farm_Carrot_L1_S3.glb`, `BLD_Farm_Cabbage_L1_S3.glb` — level 1 farm fields at growth stage 3 (Ready).

## Notes

- Exported with `blender -b --factory-startup -P tools/blender/medieval_export.py -- <folder>`.
- The full export (114 GLBs, about 13 GB) lives in `export/models/` (ignored). Current farm fields and higher building levels exceed the Design Decisions triangle/material budgets and need optimization before mass use.
