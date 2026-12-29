class_name GameSession
extends RefCounted
## Cross-scene hand-off flags (M07): the main menu decides whether the main scene
## starts a fresh village or continues from the save file.

static var load_on_start: bool = false


static func reset() -> void:
	load_on_start = false
