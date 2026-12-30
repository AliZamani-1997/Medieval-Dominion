class_name ArmorProfile
extends Resource
## One row of the Character Behaviour System §5.4 body armour or helmet table.
## Total protection is capped at 65% (CombatPolicy.protection_cap).

@export var id: StringName = &""
@export var display_name: String = ""
## Protection share (0.15 = 15%).
@export var protection: float = 0.0
## Speed penalty (share).
@export var speed_penalty: float = 0.0
## Loadout slot this armour occupies: BODY or HEAD.
@export var slot: StringName = &"BODY"
## Equipment definition ids that count as this armour when carried.
@export var definition_ids: Array[StringName] = []
