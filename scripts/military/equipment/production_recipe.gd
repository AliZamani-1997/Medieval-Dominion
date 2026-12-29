class_name ProductionRecipe
extends Resource
## Workshop production recipe for military equipment (Military Equipment Production §6.3).

@export var recipe_id: StringName = &""
@export var display_name: String = ""
@export var output_definition_id: StringName = &""
## Material inputs consumed from the government store when a job starts: good -> units.
@export var inputs: Dictionary = {}
@export var required_workshop_type: StringName = &""
## Civilian job id that must staff the job ("" = no assigned worker required).
@export var required_worker_role: StringName = &""
@export var base_duration: float = 30.0
@export var skill_requirements: Dictionary = {}
@export var quality_base: float = 0.6
@export var worker_quality_bonus: float = 0.3
@export var workshop_quality_bonus: float = 0.1
@export var recipe_version: int = 1
