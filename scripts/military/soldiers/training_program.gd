class_name TrainingProgram
extends Resource
## Scheduled military training program (Soldier System §12.1).

@export var program_id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
## Service types allowed to attend (empty = all).
@export var eligible_service_types: Array[StringName] = []
@export var duration_seconds: float = 40.0
## Government cost in hundredths of a coin, paid to the external trader when training starts.
@export var cost: int = 0
## skill_id -> XP awarded once on completion.
@export var skill_targets: Dictionary = {}
@export var fatigue_change: float = 20.0
@export var discipline_gain: float = 2.0
@export var experience_gain: float = 8.0
@export var required_facility: StringName = &""
