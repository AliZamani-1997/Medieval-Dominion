class_name EquipmentRules
extends RefCounted
## Equipment condition bands and effective attribute math (Military Equipment Production §5, §8).
## Condition bands: 90-100% Excellent, 70-89% Good, 40-69% Worn, 15-39% Damaged,
## 1-14% Critical, 0% Broken (initial balance values, configurable here).

const EXCELLENT := &"EXCELLENT"
const GOOD := &"GOOD"
const WORN := &"WORN"
const DAMAGED := &"DAMAGED"
const CRITICAL := &"CRITICAL"
const BROKEN := &"BROKEN"

const BAND_THRESHOLDS: Array[Dictionary] = [
	{"band": &"EXCELLENT", "min": 0.90},
	{"band": &"GOOD", "min": 0.70},
	{"band": &"WORN", "min": 0.40},
	{"band": &"DAMAGED", "min": 0.15},
	{"band": &"CRITICAL", "min": 0.01},
]
## A broken item contributes nothing; otherwise condition scales contribution 0.5 .. 1.0.
const MIN_CONDITION_FACTOR := 0.5
## Quality scales contribution 0.75 .. 1.0.
const QUALITY_FLOOR := 0.75


static func condition_band(ratio: float) -> StringName:
	if ratio <= 0.0:
		return BROKEN
	for entry in BAND_THRESHOLDS:
		if ratio >= float(entry["min"]):
			return entry["band"]
	return BROKEN


static func condition_factor(ratio: float) -> float:
	if ratio <= 0.0:
		return 0.0
	return MIN_CONDITION_FACTOR + (1.0 - MIN_CONDITION_FACTOR) * clampf(ratio, 0.0, 1.0)


static func quality_factor(quality: float) -> float:
	return QUALITY_FLOOR + (1.0 - QUALITY_FLOOR) * clampf(quality, 0.0, 1.0)


static func item_factor(inst: EquipmentInstance) -> float:
	if inst == null:
		return 0.0
	return condition_factor(inst.condition_ratio()) * quality_factor(inst.quality)


static func item_attributes(definition: EquipmentDefinition, inst: EquipmentInstance) -> Dictionary:
	## Effective contribution of one item: base attributes scaled by quality and condition.
	var result: Dictionary = {}
	if definition == null or inst == null:
		return result
	var factor := item_factor(inst)
	for key in definition.base_attributes:
		result[str(key)] = float(definition.base_attributes[key]) * factor
	return result


static func empty_summary() -> Dictionary:
	return {
		"assigned_count": 0,
		"protection": 0.0,
		"attack": 0.0,
		"mobility": 0.0,
		"handling": 0.0,
		"condition_ratio": 0.0,
		"broken_count": 0,
		"items": {},
	}


static func summarize_loadout(loadout: EquipmentLoadout, instances: Dictionary,
		definitions: Dictionary) -> Dictionary:
	## Effective equipment attributes for one loadout. Only the equipment layer is read.
	var result := empty_summary()
	if loadout == null:
		return result
	var condition_sum := 0.0
	for slot in loadout.assigned_instances:
		var instance_id := int(loadout.assigned_instances[slot])
		var inst: EquipmentInstance = instances.get(instance_id)
		if inst == null or not inst.is_active():
			continue
		var definition: EquipmentDefinition = definitions.get(inst.definition_id)
		if definition == null:
			continue
		var attrs := item_attributes(definition, inst)
		result["protection"] = float(result["protection"]) + float(attrs.get("protection", 0.0))
		result["attack"] = float(result["attack"]) + float(attrs.get("attack", 0.0))
		result["mobility"] = float(result["mobility"]) + float(attrs.get("mobility", 0.0))
		result["handling"] = float(result["handling"]) + float(attrs.get("handling", 0.0))
		var ratio := inst.condition_ratio()
		condition_sum += ratio
		result["assigned_count"] = int(result["assigned_count"]) + 1
		if ratio <= 0.0:
			result["broken_count"] = int(result["broken_count"]) + 1
		var item_tags: Array[StringName] = []
		for tag in definition.tags:
			item_tags.append(tag)
		result["items"][StringName(slot)] = {
			"instance_id": instance_id,
			"definition_id": inst.definition_id,
			"tags": item_tags,
			"condition_ratio": ratio,
			"quality": inst.quality,
			"band": EquipmentRules.condition_band(ratio),
			"protection": float(attrs.get("protection", 0.0)),
			"attack": float(attrs.get("attack", 0.0)),
			"mobility": float(attrs.get("mobility", 0.0)),
			"handling": float(attrs.get("handling", 0.0)),
		}
	if int(result["assigned_count"]) > 0:
		result["condition_ratio"] = condition_sum / float(result["assigned_count"])
	return result
