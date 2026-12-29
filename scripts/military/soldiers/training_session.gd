class_name TrainingSession
extends RefCounted
## One training session instance (Soldier System §12.2).

const SCHEDULED := &"SCHEDULED"
const IN_PROGRESS := &"IN_PROGRESS"
const PAUSED := &"PAUSED"
const COMPLETED := &"COMPLETED"
const CANCELLED := &"CANCELLED"

var session_id: int = 0
var person_id: int = 0
var profile_id: int = 0
var program_id: StringName = &""
var status: StringName = SCHEDULED
var elapsed_seconds: float = 0.0
var duration_seconds: float = 0.0
var cost_paid: int = 0
## Idempotence guard: rewards are applied exactly once.
var applied: bool = false
var started_at: String = ""
var completed_at: String = ""


func is_active() -> bool:
	return status == SCHEDULED or status == IN_PROGRESS or status == PAUSED
