# Forest bush

**Category:** natural_resources
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** Graphics §2 (procedural grass, bushes, flowers and ground vegetation)

## Description

A low leafy bush for scattering along forest edges and the region hills with MultiMesh. No diorama base; one foliage surface named `MH_Foliage`.

## Technical specification

- **Asset / GLB name:** `VEG_Bush_Forest_A`
- **Dimensions:** about 1.4 m wide × 1.1 m high
- **Pivot:** ground level at the centre
- **Variants:** `_A`
- **Materials:** `MH_Foliage` (wind shader in Godot) and `MH_Bark_*` for stems
- **Collision / LOD proxy:** none

## Hand-off

- **Format:** GLB, no ground plate, camera or lights; 1 unit = 1 m; transforms applied; pivot on the ground.
- **Godot import:** `godot_tools/medieval_post_import.gd`; buildings carry 10 or fewer materials and a `<name>_LOD1.glb` proxy.
- **Related docs:** `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md` §2.

## Notes

Reuse the shared builders in `tools/blender/medieval_common.py` and the existing material palette so the piece matches the current village models.
