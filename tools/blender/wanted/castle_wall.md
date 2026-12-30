# Castle wall segment

**Category:** buildings
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** Graphics §3 (castles and fortifications)

## Description

A straight stone curtain wall segment with a wall walk and crenellated parapet, used to enclose a castle or town. Must tile end to end with itself and meet the castle tower and gate at 90 degrees.

## Technical specification

- **Asset / GLB name:** `BLD_Castle_Wall_L1`
- **Dimensions:** 12 m long × 1.8 m thick × 5.5 m high (walkway at 4.2 m)
- **Pivot:** ground level at the centre of the footprint
- **Variants:** `_L1` plain curtain wall (a corner piece and a ruined variant can follow later)
- **Materials:** coursed stone (MH_Stone-like, rough 0.85), darker plinth stones, timber hoarding boards, iron brackets
- **Collision / LOD proxy:** `BLD_Castle_Wall_L1_LOD1` (4 materials, ~25% triangles)

## Hand-off

- **Format:** GLB, no ground plate, camera or lights; 1 unit = 1 m; transforms applied; pivot on the ground.
- **Godot import:** `godot_tools/medieval_post_import.gd`; buildings carry 10 or fewer materials and a `<name>_LOD1.glb` proxy.
- **Related docs:** `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md` §3.

## Notes

Reuse the shared builders in `tools/blender/medieval_common.py` and the existing material palette so the piece matches the current village models.
