# Stone road bridge

**Category:** buildings
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** Graphics §3 (bridges and roads)

## Description

A two-arch stone road bridge with low parapets, carrying the existing 1.7 m dirt road over a stream or ditch. Deck height 1.6 m, 8 m long.

## Technical specification

- **Asset / GLB name:** `BLD_Bridge_Stone_L1`
- **Dimensions:** 8 m long × 3.2 m wide × 2.4 m high (deck at 1.6 m)
- **Pivot:** ground level at the centre of the deck
- **Variants:** `_L1`
- **Materials:** stone arches, cobble deck, moss on the piers
- **Collision / LOD proxy:** `BLD_Bridge_Stone_L1_LOD1`

## Hand-off

- **Format:** GLB, no ground plate, camera or lights; 1 unit = 1 m; transforms applied; pivot on the ground.
- **Godot import:** `godot_tools/medieval_post_import.gd`; buildings carry 10 or fewer materials and a `<name>_LOD1.glb` proxy.
- **Related docs:** `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md` §3.

## Notes

Reuse the shared builders in `tools/blender/medieval_common.py` and the existing material palette so the piece matches the current village models.
