# Meadow flower cluster

**Category:** natural_resources
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** Graphics §2 (procedural grass, bushes, flowers and ground vegetation)

## Description

A small cluster of wild flowers (stems, leaves and a few coloured heads) for MultiMesh scattering in the village meadow and hills. Keep the triangle count low; the colours must read from the isometric camera.

## Technical specification

- **Asset / GLB name:** `VEG_Flower_Meadow_A`
- **Dimensions:** about 0.4 m wide × 0.35 m high
- **Pivot:** ground level at the centre
- **Variants:** `_A` with white/yellow heads (one accent colour is enough)
- **Materials:** `MH_Foliage` for stems/leaves, a bright `MH_Flower_*` for the heads
- **Collision / LOD proxy:** none

## Hand-off

- **Format:** GLB, no ground plate, camera or lights; 1 unit = 1 m; transforms applied; pivot on the ground.
- **Godot import:** `godot_tools/medieval_post_import.gd`; buildings carry 10 or fewer materials and a `<name>_LOD1.glb` proxy.
- **Related docs:** `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md` §2.

## Notes

Reuse the shared builders in `tools/blender/medieval_common.py` and the existing material palette so the piece matches the current village models.
