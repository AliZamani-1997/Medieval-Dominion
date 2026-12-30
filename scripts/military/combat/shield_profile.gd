class_name ShieldProfile
extends Resource
## One row of the Character Behaviour System §5.4 shield table (block chance, speed penalty).

@export var id: StringName = &""
@export var display_name: String = ""
## Block chance against hand weapons (front only).
@export var block: float = 0.0
## Speed penalty (share).
@export var speed_penalty: float = 0.0
## Block chance against missiles (tower shield 65%, others equal block).
@export var missile_block: float = 0.0
## Equipment definition ids that count as this shield when carried.
@export var definition_ids: Array[StringName] = []
