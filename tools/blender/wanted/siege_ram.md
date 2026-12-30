# Battering ram

**Category:** world
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** Graphics §10 (siege equipment effects)

## Description

A wheeled battering ram under a pitched timber roof with hide covering, pushed by soldiers against a gate.

## Technical specification

- **Asset / GLB name:** `ENV_Siege_Ram_A`
- **Dimensions:** 4.5 m long × 2 m wide × 2.6 m high
- **Pivot:** ground level at the centre
- **Variants:** one static model
- **Materials:** timber frame, log ram with iron head, hide roof, iron-rimmed wheels
- **Collision / LOD proxy:** optional `_LOD1`

## Hand-off

- **Format:** GLB, no ground plate, camera or lights; 1 unit = 1 m; transforms applied; pivot on the ground.
- **Godot import:** `godot_tools/medieval_post_import.gd`; buildings carry 10 or fewer materials and a `<name>_LOD1.glb` proxy.
- **Related docs:** `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md` §2.

## Notes

Reuse the shared builders in `tools/blender/medieval_common.py` and the existing material palette so the piece matches the current village models.
