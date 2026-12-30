class_name JobDefinition
extends Resource
## Static definition of a job (Society System §5, §10).
## One .tres per job lives in res://resources/jobs/.

@export var id: StringName = &""
@export var display_name: String = ""
## Aptitude weights, e.g. {"strength": 0.7, "speed": 0.3}; weights sum to 1.0.
@export var weights: Dictionary = {}
## Units produced per season at aptitude 1.0 (0 for wage jobs).
@export var base_output: float = 0.0
## Resource id produced ("" for wage jobs).
@export var product: StringName = &""
## State resource used: "land", "forest", "quarry" or "".
@export var state_resource: StringName = &""
## Wage per season in hundredths of a coin (wage jobs only).
@export var wage: int = 0
## Tool item required for full efficiency ("" = none); missing tool halves output.
@export var required_tool: StringName = &""
## Workplace places for FREE-mode job choice (Character Behaviour System §2.1); 0 = unlimited.
@export var workplace_places: int = 0
