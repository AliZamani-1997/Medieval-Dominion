class_name TutorialManager
extends RefCounted
## S14 guided tutorial: a short ordered list of first steps that advances when the player
## performs the action, can be skipped and is saved with the world. Data only; the overlay
## (`TutorialOverlay`) shows the current step and the main scene feeds it the game state.

const STEP_JOBS := &"jobs"
const STEP_SEASON := &"end_season"
const STEP_WORKSHOP := &"workshop"
const STEP_CHALLENGES := &"challenges"

const STEPS: Array[Dictionary] = [
	{"id": STEP_JOBS, "title": "Put your founders to work",
		"text": "Open the Village panel (C) and give every adult founder a job. Fit stars show who suits each job best.",
		"hint": "Village panel (C)"},
	{"id": STEP_SEASON, "title": "End the first season",
		"text": "Press N (or the clock button) to end the season. Food, wages, taxes and production settle once at season end.",
		"hint": "End season (N)"},
	{"id": STEP_WORKSHOP, "title": "Run a workshop order",
		"text": "Open the Workshops panel (P): buy raw inputs, start an order and sell the output to the trader.",
		"hint": "Workshops panel (P)"},
	{"id": STEP_CHALLENGES, "title": "Watch the challenges",
		"text": "Open the Challenges panel (K). Crises and opportunities appear from the world state; respond when one appears.",
		"hint": "Challenges panel (K)"},
]

var step_index: int = 0
var finished: bool = false
var skipped: bool = false


func current_step() -> Dictionary:
	if finished or skipped or step_index >= STEPS.size():
		return {}
	return STEPS[step_index]


func is_active() -> bool:
	return not finished and not skipped and step_index < STEPS.size()


func progress_text() -> String:
	if finished:
		return "done"
	if skipped:
		return "skipped"
	return "%d / %d" % [mini(step_index + 1, STEPS.size()), STEPS.size()]


func skip() -> void:
	if finished:
		return
	skipped = true


func update(state: Dictionary) -> bool:
	## Advances through every step whose condition is already met in the game state:
	## idle_adults / working_adults (jobs), seasons_ended, production_runs, challenges_opened.
	## Returns true when the step or the finished flag changed.
	if not is_active():
		return false
	var changed := false
	var guard := 0
	while is_active() and guard < STEPS.size() + 1:
		guard += 1
		if not _step_done(StringName(STEPS[step_index]["id"]), state):
			break
		step_index += 1
		changed = true
	if step_index >= STEPS.size() and not finished:
		finished = true
		changed = true
	return changed


func _step_done(step_id: StringName, state: Dictionary) -> bool:
	match step_id:
		STEP_JOBS:
			return int(state.get("idle_adults", 1)) == 0 and int(state.get("working_adults", 0)) > 0
		STEP_SEASON:
			return int(state.get("seasons_ended", 0)) >= 1
		STEP_WORKSHOP:
			return int(state.get("production_runs", 0)) >= 1
		STEP_CHALLENGES:
			return int(state.get("challenges_opened", 0)) >= 1
	return false


func to_dict() -> Dictionary:
	return {"step_index": step_index, "finished": finished, "skipped": skipped}


func from_dict(data: Dictionary) -> void:
	step_index = clampi(int(data.get("step_index", 0)), 0, STEPS.size())
	finished = bool(data.get("finished", false))
	skipped = bool(data.get("skipped", false))
	if step_index >= STEPS.size():
		finished = true    # a save past the last step is a finished tutorial
