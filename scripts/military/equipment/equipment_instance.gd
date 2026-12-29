class_name EquipmentInstance
extends RefCounted
## One physical piece of military equipment (Military Equipment Production §3.2).
## An active item exists in exactly one inventory or custody location. Retired items
## (SALVAGED, LOST) keep their record for history and can never be reused.

## Statuses.
const IN_STORAGE := &"IN_STORAGE"
const ASSIGNED := &"ASSIGNED"
const IN_REPAIR := &"IN_REPAIR"
const RECOVERABLE := &"RECOVERABLE"
const RECOVERED := &"RECOVERED"
const SALVAGED := &"SALVAGED"
const LOST := &"LOST"

var instance_id: int = 0
var definition_id: StringName = &""
## Intrinsic production/acquisition quality, 0..1. Distinct from condition.
var quality: float = 0.9
var current_durability: float = 100.0
var maximum_durability: float = 100.0
## "government", "household" or "person".
var owner_type: String = "government"
var owner_id: int = 0
## Person carrying the item; -1 when in storage or a workshop.
var custodian_person_id: int = -1
## Loadout slot while assigned (MAIN_HAND, BODY, ...); empty otherwise.
var equipped_slot: StringName = &""
## Storage, loadout, workshop, battlefield or registry location id.
var inventory_id: String = ""
var production_batch_id: String = ""
var acquired_at: String = ""
var repair_history: Array[Dictionary] = []
var item_status: StringName = IN_STORAGE
## Owner authorization for militia service use of privately owned equipment.
var service_use_authorized: bool = false


func condition_ratio() -> float:
	if maximum_durability <= 0.0:
		return 0.0
	return clampf(current_durability / maximum_durability, 0.0, 1.0)


func condition_band() -> StringName:
	return EquipmentRules.condition_band(condition_ratio())


func is_active() -> bool:
	return item_status != SALVAGED and item_status != LOST


func is_in_storage() -> bool:
	return item_status == IN_STORAGE


func is_assigned() -> bool:
	return item_status == ASSIGNED
