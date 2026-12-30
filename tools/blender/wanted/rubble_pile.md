# Rubble pile

**Category:** world
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** Graphics §11 (building damage and destruction)

## Description

A static pile of stone blocks, broken timber and thatch for destroyed buildings and siege impacts, scattered at ground level so it can replace a collapsed structure.

## Technical specification

- **Asset / GLB name:** `ENV_Rubble_Pile_A`
- **Dimensions:** about 5 m × 4 m × 1.2 m
- **Pivot:** ground level at the centre
- **Variants:** one model (rotate/scale in Godot for variety)
- **Materials:** stone, charred timber, thatch
- **Collision / LOD proxy:** none needed

## Hand-off

- **Format:** GLB, no ground plate, camera or lights; 1 unit = 1 m; transforms applied; pivot on the ground.
- **Godot import:** `godot_tools/medieval_post_import.gd`; buildings carry 10 or fewer materials and a `<name>_LOD1.glb` proxy.
- **Related docs:** `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md` §2.

## Notes

Reuse the shared builders in `tools/blender/medieval_common.py` and the existing material palette so the piece matches the current village models.
