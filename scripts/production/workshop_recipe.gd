class_name WorkshopRecipe
extends Resource
## Data-driven civilian workshop recipe (Resource Economy §9, Closed Living Economy §11).
## Inputs are consumed once when an order starts; outputs are created once when it completes.

@export var recipe_id: StringName = &""
@export var display_name: String = ""
## Workshop that runs the recipe: sawmill, splitter, mill, bakery or brickworks.
@export var workshop_type: StringName = &""
## good -> units consumed per run.
@export var inputs: Dictionary = {}
## good -> units produced per run.
@export var outputs: Dictionary = {}
## Simulation seconds of workshop work at 1x speed.
@export var base_duration: float = 20.0
