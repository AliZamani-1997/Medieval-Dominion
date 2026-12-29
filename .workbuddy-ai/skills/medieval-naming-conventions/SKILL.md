---
name: medieval-naming-conventions
description: "Authoritative naming and namespace conventions for the Medieval Dominion repository. Load this whenever naming or renaming a Blender asset, GLB export, material, texture, Godot script, scene, Resource, gameplay identifier, documentation file, or folder; and when checking whether a name follows project standards. Covers asset prefixes, building and farm hand-off names, GDScript and data ID styles, documentation and tool file names, and reference-checking rules."
agent_created: true
---

# Medieval Dominion — Naming and Namespace Conventions

## Source of truth and precedence

1. `docs/rules/Medieval_Dominion_Design_Decisions.md` wins where any other document disagrees (explicit precedence).
2. `docs/architecture/Graphics.md` §4.3 defines asset name prefixes and examples.
3. `docs/architecture/blender_godot_task_split.md` defines the Blender-to-Godot hand-off names.
4. `docs/rules/` system docs define gameplay IDs, enums, and manager class names.
5. Full catalogs and examples live in `references/naming-catalog.md`.

## Asset namespace (Blender objects and GLB files)

Format: `<PREFIX>_<Type>_<Variant>_<Level_or_Stage>_<Revision>`, underscore-separated with PascalCase segments. The prefix is always uppercase.

| Prefix | Meaning | Example |
| --- | --- | --- |
| `BLD_` | Buildings and farm fields | `BLD_Castle_Wall_Stone_A`, `BLD_House_L1` |
| `CHR_` | Characters (soldiers, civilians) | `CHR_Soldier_Infantry_Base`, `CHR_Civilian_Farmer_A` |
| `ANM_` | Animation clips | `ANM_Soldier_Walk`, `ANM_Soldier_Attack_Sword` |
| `WPN_` | Weapons | `WPN_Sword_Infantry_A` |
| `ARM_` | Armor and helmets | `ARM_Helmet_Iron_A` |
| `VEG_` | Trees, bushes, vegetation | `VEG_Tree_Oak_A`, `VEG_Bush_Forest_A` |
| `ENV_` | Environment props | `ENV_Rock_Cliff_A` |
| `VFX_` | Visual effects | `VFX_Fire_Small_A` |
| `MAT_` | Materials | `MAT_Stone_Masonry_A` |
| `TEX_` | Textures, with map suffix | `TEX_Stone_Masonry_A_Albedo` (`_Normal`, `_Roughness`, `_Metallic`, `_AO`) |

**Mandatory hand-off names:**
- Buildings: `BLD_<Type>_L<level>` — e.g. `BLD_House_L1`, `BLD_Sawmill_L2`, `BLD_Stonecutter_L3`.
- Farms: `BLD_Farm_<Crop>_L<level>_S<stage>` — add crop and growth stage.
- Reduced distant-view proxy: `BLD_<Type>_L<level>_LOD1` (GLB in `assets/models/`, loaded by `StageBuilder` past 80 m). Its materials carry the `_LOD1` suffix.
- Use `_A`, `_B` for visual variants and `Base` for a base character model.
- Blender source collection prefixes must stay compatible with `medieval_common.py`'s `PREFIXES`: `MedievalHouse`, `MedievalSawmill`, `MedievalStonecutter`, `MedievalFarm`, `MedievalResource` (plus `MedievalCharacter`, `MedievalResource_animal`, `MedievalResource_terrain`). `clear_all()` removes collections with those prefixes.

## Godot namespace

- Resource paths use `res://` (e.g. `res://materials/<material_name>.tres`).
- Post-import script is `res://tools/medieval_post_import.gd` per Design Decisions; `godot_tools/medieval_post_import.gd` is the local source copy.
- Class, manager, and node-type names: PascalCase — `AnimalManager`, `AnimalRegistry`, `ChallengeManager`, `Worker`, `PersonData`, `AnimalSpeciesDefinition`.
- Functions, variables, and data fields: snake_case — `person_id`, `animal_id`, `species_id`, `parent_ids`, `group_id`, `owner_id`, `service_profile_id`, `cooldown_duration`, `government_treasury`.
- Constants, enum values, and resource IDs: UPPER_SNAKE_CASE — `WHEAT`, `BARLEY`, `LOG`, `SLEEPING`, `WORKING`, `BODY_CLOTHING`, `FOOTWEAR`.
- Save/load identifiers must be stable and versioned; runtime IDs must never be regenerated on load.

## Documentation, tools, and skill namespace

- `docs/rules/Medieval_Dominion_<System>.md` — gameplay rules.
- `docs/architecture/<Topic>.md`, `docs/quality/<Topic>.md`, `docs/tools/<Topic>.md` — architecture, quality targets, tool guides.
- `tools/blender/medieval_<area>.py` — Blender generators; `medieval_export.py` — batch export.
- `tools/blender/wanted/<item_name>.md` — one request per missing Blender-owned item.
- Project skills: `medieval-<topic>` in `.workbuddy-ai/skills/`.

## Change rules

- Look up existing names first; prefer reusing a stable identifier over inventing a synonym.
- Never invent a new asset prefix without adding it here and updating `docs/architecture/Graphics.md` §4.3.
- Renaming an asset or identifier requires checking all references: scenes, `.tres`/`.tscn` resources, gameplay data, export scripts, docs, and folder READMEs.
- After adding or renaming a file or folder, update its folder `README.md` per the `medieval-folder-readmes` skill.
