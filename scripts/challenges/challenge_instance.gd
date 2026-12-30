class_name ChallengeInstance
extends RefCounted
## One challenge occurrence (Challenge System §5). Unique instance_id; effects and
## responses are tracked so save/load never applies them twice.

const STATUS_DETECTED := &"DETECTED"
const STATUS_PENDING := &"PENDING"
const STATUS_ACTIVE := &"ACTIVE"
const STATUS_ESCALATING := &"ESCALATING"
const STATUS_STABILIZING := &"STABILIZING"
const STATUS_RESOLVED := &"RESOLVED"
const STATUS_FAILED := &"FAILED"
const STATUS_ARCHIVED := &"ARCHIVED"
const ACTIVE_STATUSES: Array[StringName] = [
	&"DETECTED", &"PENDING", &"ACTIVE", &"ESCALATING", &"STABILIZING",
]

const SEVERITY_NAMES: Array[String] = ["Minor", "Moderate", "Major", "Critical", "Catastrophic"]

var instance_id: int = 0
var definition_id: StringName = &""
var category: StringName = &"ECONOMIC"
var severity: int = 1
var priority: int = 0
var status: StringName = STATUS_ACTIVE
var created_season: String = ""
var created_index: int = 0
var activated_index: int = 0
var resolved_index: int = -1
var parent_instance_id: int = -1
var depth: int = 0
var source: String = "simulation"
var source_event_id: int = -1
var region: StringName = &"village"
var affected_systems: Array[StringName] = []
var selected_response: StringName = &""
var final_outcome: String = ""
var applied_responses: Array[StringName] = []
var auto_resolve_index: int = -1
## One-shot effects key (chain spawning) so a chain is never applied twice.
var last_effect_key: String = ""


func is_active() -> bool:
	return ACTIVE_STATUSES.has(status)


func severity_name() -> String:
	## Severity 1 = Minor, 2 = Moderate, 3 = Major, 4 = Critical, 5 = Catastrophic.
	return SEVERITY_NAMES[clampi(severity - 1, 0, SEVERITY_NAMES.size() - 1)]


func to_dict() -> Dictionary:
	var applied: Array = []
	for response_id in applied_responses:
		applied.append(String(response_id))
	var systems: Array = []
	for system_id in affected_systems:
		systems.append(String(system_id))
	return {
		"instance_id": instance_id,
		"definition_id": String(definition_id),
		"category": String(category),
		"severity": severity,
		"priority": priority,
		"status": String(status),
		"created_season": created_season,
		"created_index": created_index,
		"activated_index": activated_index,
		"resolved_index": resolved_index,
		"parent_instance_id": parent_instance_id,
		"depth": depth,
		"source": source,
		"source_event_id": source_event_id,
		"region": String(region),
		"affected_systems": systems,
		"selected_response": String(selected_response),
		"final_outcome": final_outcome,
		"applied_responses": applied,
		"auto_resolve_index": auto_resolve_index,
		"last_effect_key": last_effect_key,
	}


static func from_dict(raw: Dictionary) -> ChallengeInstance:
	var instance := ChallengeInstance.new()
	instance.instance_id = int(raw.get("instance_id", 0))
	instance.definition_id = StringName(str(raw.get("definition_id", "")))
	instance.category = StringName(str(raw.get("category", "ECONOMIC")))
	instance.severity = int(raw.get("severity", 1))
	instance.priority = int(raw.get("priority", 0))
	instance.status = StringName(str(raw.get("status", "ACTIVE")))
	instance.created_season = str(raw.get("created_season", ""))
	instance.created_index = int(raw.get("created_index", 0))
	instance.activated_index = int(raw.get("activated_index", 0))
	instance.resolved_index = int(raw.get("resolved_index", -1))
	instance.parent_instance_id = int(raw.get("parent_instance_id", -1))
	instance.depth = int(raw.get("depth", 0))
	instance.source = str(raw.get("source", "simulation"))
	instance.source_event_id = int(raw.get("source_event_id", -1))
	instance.region = StringName(str(raw.get("region", "village")))
	for system_id in raw.get("affected_systems", []):
		instance.affected_systems.append(StringName(str(system_id)))
	instance.selected_response = StringName(str(raw.get("selected_response", "")))
	instance.final_outcome = str(raw.get("final_outcome", ""))
	for response_id in raw.get("applied_responses", []):
		instance.applied_responses.append(StringName(str(response_id)))
	instance.auto_resolve_index = int(raw.get("auto_resolve_index", -1))
	instance.last_effect_key = str(raw.get("last_effect_key", ""))
	return instance
