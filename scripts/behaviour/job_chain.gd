class_name JobChain
extends Resource
## Ordered job behaviour chain (Character Behaviour System §4): job_id + steps.
## Steps carry season flags, so one chain covers the whole year.

const SEASON_BITS: Dictionary = {"SPRING": 1, "SUMMER": 2, "AUTUMN": 4, "WINTER": 8}

@export var job_id: StringName = &""
@export var steps: Array[JobStep] = []


func steps_for_season(season_name: String) -> Array[JobStep]:
	## Steps that run in the given season, in order. Fallback-only steps (seasons 0) are skipped.
	var bit := int(SEASON_BITS.get(season_name.to_upper(), 15))
	var result: Array[JobStep] = []
	for step in steps:
		if step != null and (step.seasons & bit) != 0:
			result.append(step)
	return result


func total_seconds(season_name: String) -> float:
	var total := 0.0
	for step in steps_for_season(season_name):
		total += step.seconds
	return total


func find_step(step_id: StringName) -> JobStep:
	for step in steps:
		if step != null and step.id == step_id:
			return step
	return null
