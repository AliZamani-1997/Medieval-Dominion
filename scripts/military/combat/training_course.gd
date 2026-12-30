class_name TrainingCourse
extends Resource
## One military training course at the guard building (Character Behaviour System §6):
## a course lasts one season and improves one combat skill (0..100).

@export var id: StringName = &""
@export var display_name: String = ""
## Combat skill this course improves (melee, archery, defence, conditioning, discipline,
## leadership, field_care).
@export var skill_id: StringName = &""
@export var description: String = ""
## Extra whole attribute points per season (Conditioning: +1 to the better of strength/speed;
## the full §12 growth table waits for the owner decision on §11/§12).
@export var attribute_gains: Dictionary = {}
## Attributes the course may raise by attribute_gain (the better one is chosen).
@export var choice_attributes: Array[String] = []
@export var attribute_gain: int = 0
