# Beech tree

**Category:** natural_resources
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** Graphics §2 (tree species by biome and climate)

## Description

A fourth tree species with a broad rounded crown and smooth grey bark, to mix into the existing oak / pine / birch stands and give each region a different species mix. The Godot side drops the diorama base and only keeps the `Bark` and `Foliage` surfaces, so the foliage surface must be named `MH_Foliage`.

## Technical specification

- **Asset / GLB name:** `VEG_Tree_Beech_A`
- **Dimensions:** about 5 m tall, crown 4.5 m across (same scale as `VEG_Tree_Oak_A`)
- **Pivot:** ground level at the trunk centre
- **Variants:** `_A`
- **Materials:** `MH_Bark_*` (smooth grey bark) and `MH_Foliage`; the diorama base surfaces are ignored in Godot
- **Collision / LOD proxy:** none; instanced with MultiMesh

## Hand-off

- **Format:** GLB, no ground plate, camera or lights; 1 unit = 1 m; transforms applied; pivot on the ground.
- **Godot import:** `godot_tools/medieval_post_import.gd`; buildings carry 10 or fewer materials and a `<name>_LOD1.glb` proxy.
- **Related docs:** `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md` §2.

## Notes

Reuse the shared builders in `tools/blender/medieval_common.py` and the existing material palette so the piece matches the current village models.
