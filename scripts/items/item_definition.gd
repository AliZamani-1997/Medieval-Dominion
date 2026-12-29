class_name ItemDefinition
extends Resource
## Static definition of a durable item (Closed Living Economy §21.3).
## One .tres per item lives in res://resources/items/.

@export var item_id: StringName = &""
@export var display_name: String = ""
## "clothing", "tool" or "furniture".
@export var category: StringName = &""
## Clothing slot (BODY_CLOTHING, OUTER_CLOTHING, FOOTWEAR, HEADWEAR, GLOVES, ACCESSORY) or "".
@export var slot: StringName = &""
## Base market price in hundredths of a coin.
@export var base_price: int = 0
@export var durability_max: float = 1.0
## Condition lost per season while worn or used.
@export var wear_per_season: float = 0.05
@export var warmth: float = 0.0
@export var comfort: float = 0.0
