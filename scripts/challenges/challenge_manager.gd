class_name ChallengeManager
extends Node
## Challenge System (docs/rules/Medieval_Dominion_Challenge_System.md): sandbox challenges
## that emerge from world state (simulation events) plus context-valid random events,
## dynamic severity, dependency chains, player responses through domain APIs, configurable
## failure categories, difficulty profile, notifications and idempotent save/load.

signal challenge_started(instance: ChallengeInstance)
signal challenge_updated(instance: ChallengeInstance)
signal challenge_resolved(instance: ChallengeInstance)
signal game_over(category: StringName)
signal challenges_changed

const CHALLENGE_DIR := "res://resources/challenges/"
const SEASONS: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const CATEGORIES: Array[StringName] = [
	&"ENVIRONMENTAL", &"ECONOMIC", &"SOCIAL", &"ECOLOGICAL",
	&"MILITARY_SECURITY", &"PRODUCTION_INFRASTRUCTURE", &"POLITICAL", &"EXPANSION",
]
const FAILURE_CATEGORIES: Array[StringName] = [&"SURVIVAL", &"ECONOMIC", &"MILITARY", &"SOCIAL"]
const DETECTED_CHALLENGES: Array[StringName] = [
	&"food_shortage", &"severe_winter", &"tool_shortage", &"low_satisfaction", &"predator_threat",
]

var society: PopulationManager = null
var military: MilitaryManager = null
var weather: WeatherController = null
var animals: AnimalManager = null
var definitions: Dictionary = {}   # StringName -> ChallengeDefinition
var instances: Dictionary = {}     # int -> ChallengeInstance (active + resolved)
var event_history: Array[Dictionary] = []
var cooldowns: Dictionary = {}     # StringName -> last season index
var next_instance_id: int = 1
var next_event_id: int = 1
var rng := RandomNumberGenerator.new()
var difficulty: DifficultyProfile = DifficultyProfile.new()
var failure_config: Dictionary = {}
var failure_pressure: Dictionary = {}
var no_game_over: bool = false
var game_over_category: StringName = &""
var max_chain_depth: int = 3
var max_active_random: int = 3
## Region the settlement sits in; definitions may restrict their events to regions (§4.3).
var current_region: StringName = &"village"
var season_index: int = 0
var last_processed_season: String = ""


func setup(society_ref: PopulationManager, military_ref: MilitaryManager,
		weather_ref: WeatherController, animals_ref: AnimalManager, seed_value: int = 1) -> void:
	society = society_ref
	military = military_ref
	weather = weather_ref
	animals = animals_ref
	rng.seed = seed_value
	_load_definitions()
	_reset_state()


func _load_definitions() -> void:
	definitions.clear()
	var files := DirAccess.get_files_at(CHALLENGE_DIR)
	if files == null:
		return
	var names: Array[String] = []
	for file_name in files:
		if file_name.ends_with(".tres"):
			names.append(file_name)
	names.sort()
	for file_name in names:
		var res := load(CHALLENGE_DIR + file_name)
		if res is ChallengeDefinition:
			definitions[res.challenge_id] = res


func _reset_state() -> void:
	instances.clear()
	event_history.clear()
	cooldowns.clear()
	failure_config = _default_failure_config()
	failure_pressure = {"SURVIVAL": 0, "ECONOMIC": 0, "MILITARY": 0, "SOCIAL": 0}
	no_game_over = false
	game_over_category = &""
	next_instance_id = 1
	next_event_id = 1
	season_index = 0
	last_processed_season = ""
	current_region = &"village"
	difficulty = DifficultyProfile.new()


func _default_failure_config() -> Dictionary:
	return {
		"SURVIVAL": {"enabled": true, "grace_seasons": 2, "threshold": 0},
		"ECONOMIC": {"enabled": false, "grace_seasons": 2, "threshold": 0},
		"MILITARY": {"enabled": false, "grace_seasons": 2, "threshold": 4},
		"SOCIAL": {"enabled": false, "grace_seasons": 1, "threshold": 1},
	}


# ------------------------------------------------------------------ configuration

func set_failure(category: StringName, enabled: bool, grace_seasons: int = -1, threshold: int = -1) -> void:
	if not FAILURE_CATEGORIES.has(category):
		return
	var cfg: Dictionary = failure_config.get(category, {"enabled": false, "grace_seasons": 1, "threshold": 0})
	cfg["enabled"] = enabled
	if grace_seasons >= 0:
		cfg["grace_seasons"] = grace_seasons
	if threshold >= 0:
		cfg["threshold"] = threshold
	failure_config[category] = cfg


func set_no_game_over(value: bool) -> void:
	no_game_over = value


func is_game_over() -> bool:
	return game_over_category != &""


# ------------------------------------------------------------------ queries

func is_active(instance: ChallengeInstance) -> bool:
	return instance != null and instance.is_active()


func active_instances() -> Array[ChallengeInstance]:
	var result: Array[ChallengeInstance] = []
	for instance in instances.values():
		if instance.is_active():
			result.append(instance)
	result.sort_custom(func(a: ChallengeInstance, b: ChallengeInstance) -> bool:
		if a.severity != b.severity:
			return a.severity > b.severity
		return a.instance_id < b.instance_id)
	return result


func active_count() -> int:
	var count := 0
	for instance in instances.values():
		if instance.is_active():
			count += 1
	return count


func instance_of(definition_id: StringName) -> ChallengeInstance:
	for instance in instances.values():
		if instance.is_active() and instance.definition_id == definition_id:
			return instance
	return null


func active_count_of(definition_id: StringName) -> int:
	## Active instances of one definition (compared against its max_concurrent rule).
	var count := 0
	for instance in instances.values():
		if instance.is_active() and instance.definition_id == definition_id:
			count += 1
	return count


func direction_of(instance: ChallengeInstance) -> StringName:
	## Dashboard trend (§11): worsening, improving or stable from the instance status.
	if instance == null:
		return &""
	match instance.status:
		ChallengeInstance.STATUS_ESCALATING:
			return &"WORSENING"
		ChallengeInstance.STATUS_STABILIZING:
			return &"IMPROVING"
	return &"STABLE"


func recent_history(limit: int = 6) -> Array[Dictionary]:
	## Latest event-history entries, newest first (dashboard event history, §11).
	var result: Array[Dictionary] = []
	var index := event_history.size() - 1
	while index >= 0 and result.size() < limit:
		result.append(event_history[index])
		index -= 1
	return result


func _conflict_active(def: ChallengeDefinition) -> bool:
	## Conflict rules (§4.3): a definition cannot start while a conflicting definition is
	## active, in either direction (def lists the other, or the other lists def).
	for instance in instances.values():
		if not instance.is_active():
			continue
		var other := definition_of(instance)
		if other == null:
			continue
		if def.conflicts.has(other.challenge_id) or other.conflicts.has(def.challenge_id):
			return true
	return false


func definition_of(instance: ChallengeInstance) -> ChallengeDefinition:
	if instance == null:
		return null
	return definitions.get(instance.definition_id)


func available_responses(instance_id: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var instance: ChallengeInstance = instances.get(instance_id)
	var def := definition_of(instance)
	if instance == null or def == null or not instance.is_active():
		return result
	for response in def.responses:
		if instance.applied_responses.has(StringName(response.get("id", ""))):
			continue
		result.append(response.duplicate(true))
	return result


# ------------------------------------------------------------------ season processing

func process_season(season_name: String, year: int, summary) -> void:
	if definitions.is_empty():
		return
	var label := "%d %s" % [year, season_name]
	if label == last_processed_season:
		return
	last_processed_season = label
	season_index = (year - 1) * 4 + maxi(SEASONS.find(season_name), 0)

	# 1. Refresh active simulation challenges: dynamic severity, automatic resolution.
	for instance in instances.values().duplicate():
		if not instance.is_active():
			continue
		var def := definition_of(instance)
		if def == null or def.event_kind != &"SIMULATION" or not DETECTED_CHALLENGES.has(def.challenge_id):
			continue
		var measured := _detect(def.challenge_id, label)
		if bool(measured["active"]):
			var new_severity := clampi(int(measured["severity"]), 1, 4)
			if new_severity > instance.severity:
				instance.status = ChallengeInstance.STATUS_ESCALATING
			elif new_severity < instance.severity:
				instance.status = ChallengeInstance.STATUS_STABILIZING
			else:
				instance.status = ChallengeInstance.STATUS_ACTIVE
			if new_severity != instance.severity:
				instance.severity = new_severity
				instance.priority = 4 - new_severity
				challenge_updated.emit(instance)
		else:
			_resolve(instance, season_index, "automatic")

	# 2. Detect new simulation challenges.
	for def_id in definitions:
		var def: ChallengeDefinition = definitions[def_id]
		if def.event_kind != &"SIMULATION" or not DETECTED_CHALLENGES.has(def_id):
			continue
		if active_count_of(def_id) >= maxi(1, def.max_concurrent):
			continue
		var measured := _detect(def_id, label)
		if not bool(measured["active"]):
			continue
		_spawn_instance(def, clampi(int(measured["severity"]), 1, 4), season_index, "simulation", -1, 0, -1)

	# 3. Context-valid random events (eligibility, cooldown, concurrency).
	var active_random := 0
	for instance in instances.values():
		if not instance.is_active():
			continue
		var inst_def := definition_of(instance)
		if inst_def != null and inst_def.event_kind == &"RANDOM":
			active_random += 1
	for def_id in definitions:
		var def: ChallengeDefinition = definitions[def_id]
		if def.event_kind != &"RANDOM":
			continue
		if active_random >= max_active_random:
			break
		if active_count_of(def_id) >= maxi(1, def.max_concurrent):
			continue
		var last := int(cooldowns.get(def_id, -999))
		if season_index - last < def.cooldown_seasons:
			continue
		if not _eligible_random(def, season_name):
			continue
		if _conflict_active(def):
			continue
		var chance := clampf(def.weight * 0.15 * difficulty.random_event_frequency, 0.0, 1.0)
		if rng.randf() >= chance:
			continue
		cooldowns[def_id] = season_index
		var severity := 1 if def.positive else 2
		var fade := maxi(1, roundi(float(maxi(1, def.auto_resolve_seasons)) / maxf(0.25, difficulty.recovery_rate)))
		_spawn_instance(def, severity, season_index, "random", -1, 0, season_index + fade)
		active_random += 1

	# 4. Instances that fade automatically after their duration.
	for instance in instances.values().duplicate():
		if not instance.is_active():
			continue
		if instance.auto_resolve_index >= 0 and season_index >= instance.auto_resolve_index:
			_resolve(instance, season_index, "faded")

	# 5. Dependency chains (bounded depth, no cycles, one spawn per parent).
	for instance in instances.values().duplicate():
		if not instance.is_active():
			continue
		var def := definition_of(instance)
		if def == null or def.chain_child_id == &"":
			continue
		# Higher challenge escalation lowers the severity needed to trigger the chain (1.0 = rule value).
		var threshold := clampi(def.chain_severity - int(round((difficulty.challenge_escalation - 1.0) * 2.0)), 1, 4)
		if instance.severity < threshold:
			continue
		if instance.depth >= max_chain_depth or instance.last_effect_key == "chain":
			continue
		if _has_ancestor(instance, def.chain_child_id):
			continue
		var child_def: ChallengeDefinition = definitions.get(def.chain_child_id)
		if child_def == null:
			continue
		if active_count_of(def.chain_child_id) >= maxi(1, child_def.max_concurrent):
			continue
		if _conflict_active(child_def):
			continue
		instance.last_effect_key = "chain"
		_spawn_instance(child_def, 2, season_index, "chain", instance.instance_id, instance.depth + 1,
			season_index + maxi(1, child_def.auto_resolve_seasons))

	# 6. Configurable failure evaluation (sustained conditions with grace periods).
	for category in FAILURE_CATEGORIES:
		var cfg: Dictionary = failure_config.get(category, {})
		if not bool(cfg.get("enabled", false)):
			failure_pressure[category] = 0
			continue
		var condition := _failure_condition(category)
		if not condition:
			failure_pressure[category] = 0
			continue
		var pressure := int(failure_pressure.get(category, 0)) + 1
		var grace := maxi(1, int(cfg.get("grace_seasons", 1)))
		if category == &"SURVIVAL" and society != null and society.population() <= 0:
			pressure = grace    # an empty village is immediate survival failure
		failure_pressure[category] = pressure
		if pressure >= grace and game_over_category == &"" and not no_game_over:
			game_over_category = category
			_record_event("game_over", &"", category, {"season": label})
			game_over.emit(category)
			EventBus.shared().game_over.emit(category)
	if summary != null:
		summary["challenges_active"] = active_count()
	challenges_changed.emit()


# ------------------------------------------------------------------ detection and eligibility

func _detect(def_id: StringName, label: String) -> Dictionary:
	match def_id:
		&"food_shortage":
			if society == null:
				return _inactive()
			var short_households := 0
			for household in society.households.values():
				var need := society.food_need_of(household)
				if need > 0.0 and float(household.stock.get("food", 0.0)) < need * 0.999:
					short_households += 1
			if short_households <= 0:
				return _inactive()
			return {"active": true, "severity": clampi(1 + short_households / 2, 1, 4)}
		&"severe_winter":
			if weather == null:
				return _inactive()
			if weather.current_weather == WeatherController.SNOWSTORM:
				return {"active": true, "severity": 3}
			if weather.current_season == "WINTER" and weather.current_weather == WeatherController.SNOW:
				return {"active": true, "severity": 2}
			if weather.current_season == "WINTER" and weather.current_weather == WeatherController.HEAVY_RAIN:
				return {"active": true, "severity": 2}
			return _inactive()
		&"tool_shortage":
			if society == null:
				return _inactive()
			var lacking := 0
			for person in society.persons.values():
				if not person.alive or person.departed:
					continue
				if person.job_id == &"" or not society.jobs.has(person.job_id):
					continue
				var job: JobDefinition = society.jobs[person.job_id]
				if job.required_tool == &"":
					continue
				if society.tool_efficiency(person, job) < 1.0:
					lacking += 1
			if lacking <= 0:
				return _inactive()
			return {"active": true, "severity": clampi(1 + lacking / 3, 1, 3)}
		&"low_satisfaction":
			if society == null:
				return _inactive()
			var unhappy := 0
			for household in society.households.values():
				if household.satisfaction < 40.0:
					unhappy += 1
			if unhappy <= 0:
				return _inactive()
			return {"active": true, "severity": clampi(1 + unhappy / 2, 1, 4)}
		&"predator_threat":
			if animals == null:
				return _inactive()
			for threat in animals.threats:
				if str(threat.get("season", "")) == label:
					return {"active": true, "severity": 2}
			return _inactive()
	return _inactive()


func _inactive() -> Dictionary:
	return {"active": false, "severity": 0}


func _eligible_random(def: ChallengeDefinition, season_name: String) -> bool:
	if society != null:
		if society.population() < def.min_population:
			return false
		if society.treasury.balance("treasury") < def.min_treasury:
			return false
	if not def.regions.is_empty() and not def.regions.has(current_region):
		return false
	if not def.seasons.is_empty() and not def.seasons.has(StringName(season_name)):
		return false
	if not def.weather.is_empty():
		if weather == null or not def.weather.has(weather.current_weather):
			return false
	return true


func _has_ancestor(instance: ChallengeInstance, definition_id: StringName) -> bool:
	var cursor := instance
	var guard := 0
	while cursor != null and guard < 16:
		if cursor.definition_id == definition_id:
			return true
		cursor = instances.get(cursor.parent_instance_id)
		guard += 1
	return false


func _failure_condition(category: StringName) -> bool:
	var cfg: Dictionary = failure_config.get(category, {})
	match category:
		&"SURVIVAL":
			if society == null:
				return false
			if society.population() <= 0:
				return true
			for instance in instances.values():
				if not instance.is_active():
					continue
				var def := definition_of(instance)
				if def != null and def.failure_category == &"SURVIVAL" and instance.severity >= def.failure_severity:
					return true
			return false
		&"ECONOMIC":
			if society == null:
				return false
			return society.treasury.balance("treasury") < int(cfg.get("threshold", 0))
		&"MILITARY":
			var minimum := int(cfg.get("threshold", 4))
			for instance in instances.values():
				if instance.is_active() and instance.category == &"MILITARY_SECURITY" \
						and instance.severity >= minimum:
					return true
			return false
		&"SOCIAL":
			if society == null:
				return false
			return society.population() < maxi(1, int(cfg.get("threshold", 1)))
	return false


# ------------------------------------------------------------------ instances and responses

func _spawn_instance(def: ChallengeDefinition, severity: int, p_season_index: int, source: String,
		parent_instance_id: int, depth: int, auto_resolve_index: int) -> ChallengeInstance:
	var instance := ChallengeInstance.new()
	instance.instance_id = next_instance_id
	next_instance_id += 1
	instance.definition_id = def.challenge_id
	instance.category = def.category
	instance.severity = clampi(severity, 1, 4)
	instance.priority = 4 - instance.severity
	instance.status = ChallengeInstance.STATUS_ACTIVE
	instance.created_season = last_processed_season
	instance.created_index = p_season_index
	instance.activated_index = p_season_index
	instance.parent_instance_id = parent_instance_id
	instance.depth = depth
	instance.source = source
	instance.auto_resolve_index = auto_resolve_index
	instance.source_event_id = next_event_id
	instance.affected_systems = def.affected_systems.duplicate()
	instances[instance.instance_id] = instance
	_record_event("challenge_started", def.challenge_id, def.category, {
		"instance_id": instance.instance_id, "severity": instance.severity, "source": source,
	})
	challenge_started.emit(instance)
	EventBus.shared().challenge_started.emit(def.challenge_id, instance.instance_id)
	challenges_changed.emit()
	return instance


func _resolve(instance: ChallengeInstance, p_season_index: int, outcome: String) -> void:
	if not instance.is_active():
		return
	instance.status = ChallengeInstance.STATUS_RESOLVED
	instance.resolved_index = p_season_index
	instance.final_outcome = outcome
	_record_event("challenge_resolved", instance.definition_id, instance.category, {
		"instance_id": instance.instance_id, "outcome": outcome, "severity": instance.severity,
	})
	challenge_resolved.emit(instance)
	EventBus.shared().challenge_resolved.emit(instance.definition_id, instance.instance_id, outcome)
	challenges_changed.emit()


func respond(instance_id: int, response_id: StringName) -> Dictionary:
	## Applies one strategic response exactly once per instance, through domain APIs.
	var instance: ChallengeInstance = instances.get(instance_id)
	if instance == null or not instance.is_active():
		return {"ok": false, "reason": "not_active", "severity": 0, "resolved": false}
	var def := definition_of(instance)
	if def == null:
		return {"ok": false, "reason": "unknown_definition", "severity": 0, "resolved": false}
	var chosen: Dictionary = {}
	for response in def.responses:
		if StringName(response.get("id", "")) == response_id:
			chosen = response
			break
	if chosen.is_empty():
		return {"ok": false, "reason": "unknown_response", "severity": instance.severity, "resolved": false}
	if instance.applied_responses.has(response_id):
		return {"ok": false, "reason": "already_responded", "severity": instance.severity, "resolved": false}
	var cost := int(chosen.get("cost", 0))
	if cost > 0:
		if society == null or society.treasury.balance("treasury") < cost:
			return {"ok": false, "reason": "insufficient_funds", "severity": instance.severity, "resolved": false}
	if cost > 0 and not society.treasury.transfer("treasury", "trader", cost, "challenge_response"):
		return {"ok": false, "reason": "payment_failed", "severity": instance.severity, "resolved": false}
	var food_relief := float(chosen.get("food_per_household", 0.0))
	if food_relief > 0.0 and society != null:
		society.challenge_food_relief(food_relief, "challenge_food_purchase")
	var wood_relief := float(chosen.get("wood_per_household", 0.0))
	if wood_relief > 0.0 and society != null:
		society.challenge_wood_relief(wood_relief, "challenge_wood_purchase")
	instance.applied_responses.append(response_id)
	instance.selected_response = response_id
	var delta := int(chosen.get("severity_delta", 0))
	if delta != 0:
		instance.severity = clampi(instance.severity + delta, 0, 4)
		instance.priority = 4 - instance.severity
		if instance.severity > 0:
			instance.status = ChallengeInstance.STATUS_STABILIZING if delta < 0 else ChallengeInstance.STATUS_ESCALATING
	_record_event("challenge_response", instance.definition_id, instance.category, {
		"instance_id": instance.instance_id, "response_id": String(response_id), "cost": cost,
	})
	var resolved := bool(chosen.get("resolve", false)) or instance.severity <= 0
	if resolved:
		_resolve(instance, season_index, "response:" + String(response_id))
	else:
		challenge_updated.emit(instance)
		challenges_changed.emit()
	return {"ok": true, "reason": "", "severity": instance.severity, "resolved": resolved}


func _record_event(kind: String, definition_id: StringName, category: StringName, payload: Dictionary) -> void:
	event_history.append({
		"event_id": next_event_id,
		"kind": kind,
		"definition_id": String(definition_id),
		"category": String(category),
		"season": last_processed_season,
		"payload": payload.duplicate(true),
	})
	next_event_id += 1
	if event_history.size() > 200:
		event_history = event_history.slice(event_history.size() - 200)


# ------------------------------------------------------------------ save / load

func to_dict() -> Dictionary:
	var instance_list: Array = []
	for instance in instances.values():
		instance_list.append(instance.to_dict())
	var cooldown_map: Dictionary = {}
	for def_id in cooldowns:
		cooldown_map[String(def_id)] = int(cooldowns[def_id])
	return {
		"instances": instance_list,
		"event_history": event_history.duplicate(true),
		"cooldowns": cooldown_map,
		"next_instance_id": next_instance_id,
		"next_event_id": next_event_id,
		"difficulty": difficulty.to_dict(),
		"failure_config": failure_config.duplicate(true),
		"failure_pressure": failure_pressure.duplicate(),
		"no_game_over": no_game_over,
		"game_over_category": String(game_over_category),
		"season_index": season_index,
		"last_processed_season": last_processed_season,
		"current_region": String(current_region),
		"rng_state": str(rng.state),
	}


func from_dict(data: Dictionary) -> void:
	if definitions.is_empty():
		_load_definitions()
	_reset_state()
	for raw in data.get("instances", []):
		var instance := ChallengeInstance.from_dict(raw)
		instances[instance.instance_id] = instance
	for entry in data.get("event_history", []):
		event_history.append(entry.duplicate(true))
	for def_key in data.get("cooldowns", {}):
		cooldowns[StringName(str(def_key))] = int(data["cooldowns"][def_key])
	next_instance_id = int(data.get("next_instance_id", 1))
	next_event_id = int(data.get("next_event_id", 1))
	if data.has("difficulty"):
		difficulty = DifficultyProfile.new()
		difficulty.apply_dict(data["difficulty"])
	failure_config = _default_failure_config()
	for category_key in data.get("failure_config", {}):
		var cfg: Dictionary = data["failure_config"][category_key]
		failure_config[str(category_key)] = {
			"enabled": bool(cfg.get("enabled", false)),
			"grace_seasons": int(cfg.get("grace_seasons", 1)),
			"threshold": int(cfg.get("threshold", 0)),
		}
	for category_key in data.get("failure_pressure", {}):
		failure_pressure[str(category_key)] = int(data["failure_pressure"][category_key])
	no_game_over = bool(data.get("no_game_over", false))
	game_over_category = StringName(str(data.get("game_over_category", "")))
	season_index = int(data.get("season_index", 0))
	last_processed_season = str(data.get("last_processed_season", ""))
	current_region = StringName(str(data.get("current_region", "village")))
	var saved_state := int(str(data.get("rng_state", "0")))
	if saved_state != 0:
		rng.state = saved_state
	challenges_changed.emit()
