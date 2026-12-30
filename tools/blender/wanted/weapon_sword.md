# Arming sword

**Category:** characters
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** Graphics §9 (equipment-specific visual variations); the S13 open item "attachable equipment visuals" — the game already has equipment rules for this item but characters are single GLBs with no separate mesh to attach.

## Description

Straight double-edged blade, cross guard, leather-wrapped grip and round pommel; origin at the grip so it can be attached to the right-hand bone. Must read clearly at the isometric gameplay camera distance (about 25–60 m view size) and match the proportions of `CHR_Soldier_Infantry_Base` / `CHR_Militia_Spear_Base`.

## Technical specification

- **Asset / GLB name:** `WPN_Sword_Infantry_A`
- **Dimensions:** 0.95 m long (blade 0.78 m), 0.05 m wide, 0.14 m guard
- **Pivot:** at the attachment point described above, transforms applied
- **Variants:** one model; existing palette materials only (iron, wood, leather, brass)
- **Materials:** share the existing `MC_*` material palette so the item matches the characters
- **Skeleton / animation clips:** none — the mesh is parented to a character bone in Godot
- **Collision / LOD proxy:** none needed

## Hand-off

- **Format:** GLB, no ground plate, camera or lights; 1 unit = 1 m.
- **Godot import:** `godot_tools/medieval_post_import.gd`
- **Related docs:** `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md` §9, `docs/rules/Medieval_Dominion_Military_Equipment_Production_System.md`

## Notes

The equipment definitions already exist (`resources/equipment/*.tres`); this request is only for the visible mesh.
