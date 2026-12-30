class_name Activity
extends RefCounted
## One person's chosen activity for the next decision interval (Character Behaviour System §3):
## the priority layer that won, the activity state, a player-readable reason and the visual
## clip/target. Behaviour never changes stocks or money — it only explains and animates.

enum Layer { DANGER, HEALTH, COMMAND, SCHEDULE, FREE }

const LAYER_NAMES: Array[StringName] = [&"DANGER", &"HEALTH", &"COMMAND", &"SCHEDULE", &"FREE"]

## Winning priority layer.
var layer: int = Layer.SCHEDULE
## Activity state written to PersonData.current_activity.
var state: StringName = &"IDLE"
## Player-readable reason ("Going to work (Farmer)").
var reason: String = ""
## Destination kind: home, workplace, field, storage, market, church, rally_point, ...
var target: StringName = &"home"
## Animation clip of the job chain step (empty outside work).
var clip: StringName = &""
## Job chain step that is running (-1 outside work).
var step_id: StringName = &""
var step_index: int = -1
## Why the chain step is blocked ("" = not blocked).
var blocked_reason: String = ""
## Free-time choice id (family, friend, church, market, reading, practice, rest, play, study, help).
var free_choice: StringName = &""


func layer_name() -> StringName:
	return LAYER_NAMES[clampi(layer, 0, LAYER_NAMES.size() - 1)]


func is_working() -> bool:
	return state == &"WORKING"
