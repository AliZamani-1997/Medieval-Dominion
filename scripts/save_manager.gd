class_name SaveManager
extends RefCounted
## Save/load with schema versioning and a migration hook (M00, S2).
## Saves plain dictionaries to JSON under user://saves/.

const SAVE_VERSION := 1
const SAVE_DIR := "user://saves"
const SAVE_PATH := "user://saves/savegame.json"
## Migration steps: version N payload -> version N+1 payload. Empty until the first format change.
const MIGRATIONS: Dictionary = {}


static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


static func save_game(state: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var payload := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"state": state,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(payload, "\t"))
	return OK


static func migrate(payload: Dictionary) -> Dictionary:
	## Upgrades an older payload to SAVE_VERSION; returns {} when the version is unsupported.
	var version := int(payload.get("version", 0))
	if version <= 0 or version > SAVE_VERSION:
		return {}
	var current := payload.duplicate(true)
	while int(current.get("version", 0)) < SAVE_VERSION:
		var step: Callable = MIGRATIONS.get(int(current.get("version", 0)), Callable())
		if not step.is_valid():
			return {}
		current = step.call(current)
	return current


static func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var payload := migrate(parsed as Dictionary)
	if payload.is_empty():
		push_error("Unsupported save version: %d" % int((parsed as Dictionary).get("version", 0)))
		return {}
	var state: Variant = payload.get("state", {})
	if typeof(state) != TYPE_DICTIONARY:
		return {}
	return state
