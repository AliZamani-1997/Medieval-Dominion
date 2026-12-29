class_name SalvageRecipe
extends Resource
## Salvage recipe turning one equipment definition into reusable materials
## (Military Equipment Production §11). Yield scales with item condition.

@export var recipe_id: StringName = &""
@export var definition_id: StringName = &""
## Base material outputs at full condition: good -> units.
@export var outputs: Dictionary = {}
@export var recipe_version: int = 1
