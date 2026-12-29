class_name SkillDefinition
extends Resource
## Static definition of a military skill (Soldier System §10.1). Skills are learned data.

@export var skill_id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
@export var category: StringName = &"military"
@export var max_level: int = 50
## XP needed for the next level = base_xp + xp_growth * current_level.
@export var base_xp: float = 20.0
@export var xp_growth: float = 4.0
@export var related_role_tags: Array[StringName] = []
@export var performance_contribution: float = 1.0
