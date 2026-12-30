# tools/blender/wanted

Requests for Blender-owned 3D items that are missing from `tools/blender/`, one Markdown file per item
(template: `.workbuddy-ai/skills/medieval-blender-assets/references/wanted-template.md`).
Godot-owned work never goes here.

## Contents

- `castle_wall.md` — `BLD_Castle_Wall_L1`: stone curtain wall segment with battlements (Graphics §3).
- `castle_tower.md` — `BLD_Castle_Tower_L1`: square fortified tower with a timber fighting platform (Graphics §3).
- `castle_gate.md` — `BLD_Castle_Gate_L1`: gatehouse with an arched passage and portcullis (Graphics §3).
- `stone_bridge.md` — `BLD_Bridge_Stone_L1`: two-arch stone road bridge (Graphics §3).
- `siege_trebuchet.md` — `ENV_Siege_Trebuchet_A`: timber trebuchet (Graphics §10).
- `siege_ram.md` — `ENV_Siege_Ram_A`: wheeled battering ram with a roof (Graphics §10).
- `house_damaged.md` — `BLD_House_L1_Damaged` / `BLD_House_L2_Damaged`: damaged house states (Graphics §11).
- `rubble_pile.md` — `ENV_Rubble_Pile_A`: static rubble and charred beams (Graphics §11).
- `weapon_sword.md` — `WPN_Sword_Infantry_A`: attachable arming sword (Graphics §9).
- `weapon_spear.md` — `WPN_Spear_Infantry_A`: attachable spear (Graphics §9).
- `shield_heater.md` — `ARM_Shield_Heater_A`: attachable heater shield (Graphics §9).
- `helmet_kettle.md` — `ARM_Helmet_Kettle_A`: attachable kettle hat (Graphics §9).
- `tree_beech.md` — `VEG_Tree_Beech_A`: fourth tree species for biome variety (Graphics §2).
- `bush_forest.md` — `VEG_Bush_Forest_A`: low forest bush for MultiMesh scattering (Graphics §2).
- `flower_meadow.md` — `VEG_Flower_Meadow_A`: meadow flower cluster for MultiMesh scattering (Graphics §2).

## Conventions

- One item per file; do not turn a request into a Blender generator (see `medieval-blender-assets` skill).
- Asset names follow `medieval-naming-conventions` and `docs/architecture/Graphics.md` §4.3.
- Every request lists GLB name, dimensions, pivot, variants, materials and animation needs.
