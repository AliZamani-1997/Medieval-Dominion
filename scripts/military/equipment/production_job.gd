class_name ProductionJob
extends RefCounted
## One workshop production job (Military Equipment Production §6.4).

const QUEUED := &"QUEUED"
const WAITING_FOR_MATERIALS := &"WAITING_FOR_MATERIALS"
const WAITING_FOR_WORKERS := &"WAITING_FOR_WORKERS"
const IN_PROGRESS := &"IN_PROGRESS"
const PAUSED := &"PAUSED"
const COMPLETED := &"COMPLETED"
const CANCELLED := &"CANCELLED"
const FAILED := &"FAILED"
const ACTIVE_STATUSES: Array[StringName] = [
	&"QUEUED", &"WAITING_FOR_MATERIALS", &"WAITING_FOR_WORKERS", &"IN_PROGRESS", &"PAUSED",
]

var job_id: int = 0
var recipe_id: StringName = &""
var workshop_id: StringName = &""
var assigned_workers: Array[int] = []
## Inputs actually consumed when the job started.
var input_reservations: Dictionary = {}
var progress: float = 0.0
var status: StringName = QUEUED
var output_batch_id: String = ""
var output_instance_id: int = -1
## Idempotence guard: a completed job creates its output exactly once.
var output_created: bool = false
var created_at: String = ""
var completed_at: String = ""


func is_active() -> bool:
	return ACTIVE_STATUSES.has(status)
