class_name SoldierRoleDefinition
extends Resource
## Configurable soldier role assignment requirements (Soldier System §11).
## Roles are flexible assignments, not immutable classes.

@export var role_id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
## skill_id -> minimum level.
@export var required_skills: Dictionary = {}
@export var min_readiness: float = 40.0
@export var allowed_service_types: Array[StringName] = []
## slot StringName -> acceptable equipment tags (any one matches).
@export var required_equipment: Dictionary = {}
## Suitability weights over person attributes (0..100) and military skills.
@export var attribute_weights: Dictionary = {}
@export var skill_weights: Dictionary = {}
