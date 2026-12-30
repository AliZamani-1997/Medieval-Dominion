# Trebuchet

**Category:** world
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** Graphics §10 (siege equipment effects)

## Description

A timber counterweight trebuchet on a wheeled frame for siege events: long throwing arm, counterweight box and sling, readable from the isometric camera.

## Technical specification

- **Asset / GLB name:** `ENV_Siege_Trebuchet_A`
- **Dimensions:** 6 m long × 3 m wide × 5.5 m high (arm raised)
- **Pivot:** ground level at the centre of the frame
- **Variants:** one static model; an `attack` clip (arm swinging, 1.2 s, non-looping) is welcome
- **Materials:** weathered timber, iron fittings, rope
- **Collision / LOD proxy:** optional `_LOD1`

## Hand-off

- **Format:** GLB, no ground plate, camera or lights; 1 unit = 1 m; transforms applied; pivot on the ground.
- **Godot import:** `godot_tools/medieval_post_import.gd`; buildings carry 10 or fewer materials and a `<name>_LOD1.glb` proxy.
- **Related docs:** `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md` §2.

## Notes

Reuse the shared builders in `tools/blender/medieval_common.py` and the existing material palette so the piece matches the current village models.
