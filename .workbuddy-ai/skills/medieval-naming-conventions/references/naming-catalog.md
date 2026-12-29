# Naming catalog — source examples

Quoted from the project documents; consult these files for the authoritative context.

## Asset names (`docs/architecture/Graphics.md` §4.3)

```text
BLD_Castle_Wall_Stone_A
BLD_House_Timber_Small_A
CHR_Soldier_Infantry_Base
CHR_Civilian_Farmer_A
ANM_Soldier_Walk
ANM_Soldier_Attack_Sword
WPN_Sword_Infantry_A
ARM_Helmet_Iron_A
VEG_Tree_Oak_A
VEG_Bush_Forest_A
ENV_Rock_Cliff_A
VFX_Fire_Small_A
MAT_Stone_Masonry_A
TEX_Stone_Masonry_A_Albedo
```

## Export names (`tools/blender/medieval_export.py` and `docs/architecture/blender_godot_task_split.md`)

```text
BLD_House_L1 .. BLD_House_L3
BLD_House_L1_LOD1 .. BLD_House_L3_LOD1
BLD_Sawmill_L1 .. BLD_Sawmill_L3
BLD_Stonecutter_L1 .. BLD_Stonecutter_L3
BLD_Farm_<Crop>_L<level>_S<stage>
VEG_Crop_<Crop>_S<stage>
terrain.glb
```

Hand-off: GLB, 1 unit = 1 m, applied transforms, pivot on the ground at plot centre, no ground plate / camera / lights.

## Gameplay identifiers (`docs/rules/`)

- Entity IDs: `PersonID` / `person_id`, `animal_id`, `species_id`, `parent_ids`, `group_id`, `owner_id`, `service_profile_id`.
- Daily-routine and activity enum values: `SLEEPING`, `WAKING`, `EATING`, `PREPARING_FOR_WORK`, `TRAVELLING`, `WORKING`, `RESTING`, `SOCIALIZING`, `HOUSEHOLD_TASK`, `SHOPPING`, `WORSHIP`, `SICK`, `UNEMPLOYED`, `IDLE`.
- Equipment slots: `BODY_CLOTHING`, `OUTER_CLOTHING`, `FOOTWEAR`, `HEADWEAR`, `GLOVES`, `ACCESSORY`.
- Resource IDs (sample): `WHEAT`, `BARLEY`, `RYE`, `CORN`, `POTATO`, `CARROT`, `CABBAGE`, `ONION`, `BEET`, `GRAPES`, `APPLE`, `BERRIES`, `FLAX`, `COTTON`, `LOG`, `BRANCH`, `RESIN`.
- Manager / data class names: `AnimalSpeciesDefinition`, `AnimalData`, `AnimalRegistry`, `AnimalManager`, `ChallengeManager`, `ChallengeInstance`, `DifficultyProfile`, `ChallengeDashboard`, `ChallengeEventBridge`, `Worker`, `PersonData`.
- Config fields: `cooldown_duration`, `probability_weight`, `eligibility_conditions`, `region_restrictions`, `conflict_rules`, `maximum_concurrent_instances`, `failure_threshold`, `grace_period`, `recovery_condition`, `government_treasury`, `external_trade_account`, `condition`, `durability`, `equipment_slot`.
