class_name EquipmentLoadout
extends RefCounted
## Equipment assigned to one person (Military Equipment Production §4.4).
## References equipment instances by id; never copies item data.

var loadout_id: int = 0
var person_id: int = 0
var source_template_id: StringName = &""
var applied_template_revision: int = 0
## slot StringName -> equipment instance id.
var assigned_instances: Dictionary = {}
## Template slots that could not be filled with an available instance.
var missing_slots: Array[StringName] = []
## VALID, INCOMPLETE or INVALID.
var validation_state: StringName = &"VALID"
var last_modified: String = ""


func assigned_instance_ids() -> Array[int]:
	var ids: Array[int] = []
	for slot in assigned_instances:
		ids.append(int(assigned_instances[slot]))
	ids.sort()
	return ids
