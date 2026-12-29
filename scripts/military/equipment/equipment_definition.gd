class_name EquipmentDefinition
extends Resource
## Static definition of a military equipment type (Military Equipment Production §3.1).
## One .tres per item lives in res://resources/equipment/. Never hard-codes a soldier class.

@export var definition_id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
## Gameplay category: weapon, shield, body_armor, head_armor, footwear.
@export var category: StringName = &""
## Loadout slots this item can occupy (MAIN_HAND, OFF_HAND, HEAD, BODY, ...).
@export var compatible_slots: Array[StringName] = []
## Capability tags used by role compatibility (melee, polearm, ranged, shield, light_armor, ...).
@export var tags: Array[StringName] = []
## Contributions before quality and condition: protection, attack, mobility, handling.
@export var base_attributes: Dictionary = {}
@export var production_recipe_id: StringName = &""
@export var base_production_time: float = 30.0
## Market price in hundredths of a coin.
@export var base_market_value: int = 0
## Durability points at quality 1.0; lower quality reduces the maximum.
@export var base_durability: float = 100.0
## Durability points lost per season of active service (assigned to a soldier).
@export var wear_per_season: float = 2.0
@export var repair_profile_id: StringName = &""
@export var salvage_profile_id: StringName = &""
@export var weight: float = 1.0
@export var visual_asset: String = ""

# Repair profile values (configurable balance data).
@export var repairable: bool = true
@export var repair_material: StringName = &""
## Material units consumed per started 25 durability points missing.
@export var repair_material_per_step: int = 1
## Repair service fee in hundredths per missing durability point (citizen-owned items).
@export var repair_cost_per_point: int = 1
## Seconds of simulation time per missing durability point.
@export var repair_seconds_per_point: float = 0.5
## Share of the missing durability restored by one repair.
@export var repair_restore_fraction: float = 0.85
## Maximum durability permanently lost by one repair.
@export var repair_max_durability_loss: float = 1.5
## Salvage recipe id in res://resources/equipment/salvage/ ("" = none).
@export var salvage_recipe_id: StringName = &""


func attribute(key: String) -> float:
	return float(base_attributes.get(key, 0.0))


func has_tag(tag: StringName) -> bool:
	return tags.has(tag)
