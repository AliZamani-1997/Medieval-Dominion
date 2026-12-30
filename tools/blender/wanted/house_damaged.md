# Damaged house states

**Category:** buildings
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** Graphics §11 (building damage and destruction)

## Description

Damaged variants of the existing houses so heavy wear and destruction show broken roofs, missing thatch and charred beams instead of only a soot overlay. Same footprint, pivot and material names as `BLD_House_L1` / `BLD_House_L2` so the game can swap them in place.

## Technical specification

- **Asset / GLB names:** `BLD_House_L1_Damaged`, `BLD_House_L2_Damaged`
- **Dimensions:** identical footprints to `BLD_House_L1` / `BLD_House_L2`
- **Pivot:** ground level at plot centre (same as the intact model)
- **Variants:** one damaged state per level (roof holes, collapsed corner, charred timbers)
- **Materials:** same palette as the intact house, darkened and charred; 10 or fewer
- **Collision / LOD proxy:** `_LOD1` proxy

## Hand-off

- **Format:** GLB, no ground plate, camera or lights; 1 unit = 1 m; transforms applied; pivot on the ground.
- **Godot import:** `godot_tools/medieval_post_import.gd`; buildings carry 10 or fewer materials and a `<name>_LOD1.glb` proxy.
- **Related docs:** `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md` §3.

## Notes

Reuse the shared builders in `tools/blender/medieval_common.py` and the existing material palette so the piece matches the current village models.
