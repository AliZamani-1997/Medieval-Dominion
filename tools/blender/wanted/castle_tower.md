# Castle tower

**Category:** buildings
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** Graphics §3 (castles and fortifications)

## Description

A square fortified stone tower with a timber fighting platform and hipped roof, taller and heavier than the existing guard keep (`BLD_Guard_L3`), meant as the corner piece of a castle wall ring.

## Technical specification

- **Asset / GLB name:** `BLD_Castle_Tower_L1`
- **Dimensions:** 6 m × 6 m footprint, 11 m high
- **Pivot:** ground level at the centre of the footprint
- **Variants:** `_L1`
- **Materials:** stone, timber platform, dark shingle roof, iron hinges
- **Collision / LOD proxy:** `BLD_Castle_Tower_L1_LOD1`

## Hand-off

- **Format:** GLB, no ground plate, camera or lights; 1 unit = 1 m; transforms applied; pivot on the ground.
- **Godot import:** `godot_tools/medieval_post_import.gd`; buildings carry 10 or fewer materials and a `<name>_LOD1.glb` proxy.
- **Related docs:** `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md` §3.

## Notes

Reuse the shared builders in `tools/blender/medieval_common.py` and the existing material palette so the piece matches the current village models.
