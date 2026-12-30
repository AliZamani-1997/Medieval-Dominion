class_name WeaponProfile
extends Resource
## One row of the Character Behaviour System §5.4 weapon table. Data only: the fighting role
## follows the carried item (§5.3), never a permanent class.

@export var id: StringName = &""
@export var display_name: String = ""
## Base damage before strength, quality, condition, protection and resilience.
@export var damage: float = 5.0
## Reach (melee, m) or range (ranged, m).
@export var reach: float = 0.7
## Seconds per attack.
@export var attack_seconds: float = 1.2
## Animation clip (matches medieval_character.py).
@export var clip: StringName = &"SLASH"
@export var ranged: bool = false
## Shots carried (0 = not a missile weapon).
@export var ammo: int = 0
@export var two_handed: bool = false
## Share of the target's protection ignored (mace, crossbow: 0.3).
@export var armour_pierce: float = 0.0
## Multiplier on the defender's shield block (flail: 0.5).
@export var shield_block_multiplier: float = 1.0
## Damage multiplier against charging animals (spear: 1.5).
@export var charge_multiplier: float = 1.0
## Equipment definition / tool item ids that count as this weapon when carried.
@export var definition_ids: Array[StringName] = []
