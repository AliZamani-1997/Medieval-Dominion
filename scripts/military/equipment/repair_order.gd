class_name RepairOrder
extends RefCounted
## One equipment repair order (Military Equipment Production §9).

const REQUESTED := &"REQUESTED"
const WAITING_FOR_MATERIALS := &"WAITING_FOR_MATERIALS"
const QUEUED := &"QUEUED"
const IN_PROGRESS := &"IN_PROGRESS"
const COMPLETED := &"COMPLETED"
const CANCELLED := &"CANCELLED"
const UNREPAIRABLE := &"UNREPAIRABLE"
const ACTIVE_STATUSES: Array[StringName] = [&"REQUESTED", &"WAITING_FOR_MATERIALS", &"QUEUED", &"IN_PROGRESS"]

var repair_id: int = 0
var equipment_instance_id: int = 0
var owner_type: String = "government"
var owner_id: int = 0
var repair_location_id: StringName = &""
var required_materials: Dictionary = {}
var repair_cost: int = 0
var repair_duration: float = 0.0
var progress: float = 0.0
var durability_before: float = 0.0
var durability_after: float = 0.0
var status: StringName = REQUESTED
## Idempotence guard: a completed repair is applied exactly once.
var applied: bool = false
var created_at: String = ""
var completed_at: String = ""


func is_active() -> bool:
	return ACTIVE_STATUSES.has(status)
