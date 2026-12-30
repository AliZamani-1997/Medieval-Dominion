class_name SaveManager
extends RefCounted
## Save/load with schema versioning and a migration hook (M00, S2).
## Saves plain dictionaries to JSON under user://saves/.

## Save schema history:
##   1 — initial schema (S2)
##   2 — adds the guided tutorial section (S14); v1 saves load as tutorial finished.
const SAVE_VERSION := 2
const SAVE_DIR := "user://saves"
const SAVE_PATH := "user://saves/savegame.json"
## Migration steps: version N payload -> version N+1 payload (see `_migrate_step`).
const MIGRATIONS: Dictionary = {1: "v1_to_v2"}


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
		var from_version := int(current.get("version", 0))
		if not MIGRATIONS.has(from_version):
			return {}
		current = _migrate_step(from_version, current)
		if current.is_empty():
			return {}
	return current


static func _migrate_step(version: int, payload: Dictionary) -> Dictionary:
	match version:
		1:
			return _migrate_v1_to_v2(payload)
	return {}


static func _migrate_v1_to_v2(payload: Dictionary) -> Dictionary:
	## v2 adds the guided tutorial state. Saves made before the tutorial existed count as
	## finished so returning players are not shown the first-steps card; a broken state value
	## is kept untouched for the state shape check in load_game.
	var migrated := payload.duplicate(true)
	migrated["version"] = 2
	var state: Variant = migrated.get("state", {})
	if typeof(state) == TYPE_DICTIONARY:
		var state_dict: Dictionary = state
		if not state_dict.has("tutorial"):
			state_dict["tutorial"] = {"step_index": 0, "finished": true, "skipped": true}
		migrated["state"] = state_dict
	return migrated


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
