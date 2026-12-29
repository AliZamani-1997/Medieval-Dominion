class_name EquipmentTemplate
extends Resource
## Reusable starting equipment configuration (Military Equipment Production §4.2).
## Describes desired items per slot; it never creates or owns equipment instances.

@export var template_id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
## Incremented when the template is edited; existing individual loadouts are untouched.
@export var revision: int = 1
## slot StringName -> equipment definition id.
@export var slots: Dictionary = {}
