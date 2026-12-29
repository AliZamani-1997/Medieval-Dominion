class_name SaveManager
extends RefCounted
## Save/load skeleton with schema versioning (M00).
## Saves plain dictionaries to JSON under user://saves/.

const SAVE_VERSION := 1
const SAVE_DIR := "user://saves"
const SAVE_PATH := "user://saves/savegame.json"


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


static func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = parsed
	var version := int(data.get("version", 0))
	if version <= 0 or version > SAVE_VERSION:
		push_error("Unsupported save version: %d" % version)
		return {}
	var state: Variant = data.get("state", {})
	if typeof(state) != TYPE_DICTIONARY:
		return {}
	return state
