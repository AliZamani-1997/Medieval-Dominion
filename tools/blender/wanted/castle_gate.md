# Castle gatehouse

**Category:** buildings
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** Graphics §3 (castles and fortifications)

## Description

A stone gatehouse with an arched passage, a raised portcullis, flanking towers and a timber door, fitting a 12 m wall line and a 3 m wide road.

## Technical specification

- **Asset / GLB name:** `BLD_Castle_Gate_L1`
- **Dimensions:** 10 m wide × 4.5 m deep × 8 m high, passage 3 m wide × 3.6 m high
- **Pivot:** ground level at the centre of the passage
- **Variants:** `_L1`
- **Materials:** stone, timber gate and portcullis, iron bands
- **Collision / LOD proxy:** `BLD_Castle_Gate_L1_LOD1`; the passage must stay walkable (no collision box across the opening)

## Hand-off

- **Format:** GLB, no ground plate, camera or lights; 1 unit = 1 m; transforms applied; pivot on the ground.
- **Godot import:** `godot_tools/medieval_post_import.gd`; buildings carry 10 or fewer materials and a `<name>_LOD1.glb` proxy.
- **Related docs:** `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md` §3.

## Notes

Reuse the shared builders in `tools/blender/medieval_common.py` and the existing material palette so the piece matches the current village models.
