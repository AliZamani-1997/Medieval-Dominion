# <Item name>

**Category:** <characters | buildings | natural_resources | world | other>
**Status:** Wanted — not present in `tools/blender/`
**Requested for:** <what gameplay/visual feature needs it>

## Description

<What the item is, its medieval role, and how it appears from the isometric camera.>

## Technical specification

- **Asset / GLB name:** `<BLD_... / CHR_... / ANM_... / VEG_... / ENV_...>`
- **Dimensions ( metres, 1 unit = 1 m):** <width × depth × height>
- **Pivot:** ground level at plot centre, transforms applied
- **Variants / levels / states:** <e.g. L1–L3, damaged states, growth stages>
- **Materials (base colour, roughness, metallic, bump strength/scale):** <list>
- **Skeleton / animation clips:** <none, or list of clips>
- **Collision / LOD proxy:** <needed or not; Blender supplies simplified mesh only if needed>

## Hand-off

- **Format:** GLB, no ground plate, camera, or lights
- **Godot import:** `godot_tools/medieval_post_import.gd`
- **Related docs:** <links to `docs/architecture/blender_godot_task_split.md` and relevant `docs/rules/` files>

## Notes

<Any references, proportions relative to existing assets in `tools/blender/`, or constraints.>
