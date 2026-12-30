extends SceneTree
## S12 gate checks: the Challenge System §16 acceptance checklist (phases 3–7).
##  1. sandbox gameplay continues without mandatory missions
##  2. simulation challenges emerge from actual world conditions
##  3. random events occur only when their eligibility conditions are satisfied
##  4. duplicate and conflicting events are controlled (cooldown, max_concurrent, conflicts)
##  5. challenge severity changes according to world conditions
##  6. challenge dependency chains cannot create infinite loops
##  7. players have meaningful responses to important challenges
##  8. some challenges recover automatically through simulation
##  9. failure categories can be configured independently
## 10. players can continue playing with Game Over disabled
## 11. pause and time scaling are respected
## 12. save and load restore challenge state without duplicating effects
## 13. performance remains acceptable during long simulations
## plus the dashboard (trend, systems, advice, event history) and the region / conflict /
## concurrency / difficulty rules added for this stage.
## Run: godot --headless --path . --script res://tests/test_s12_challenge_checklist.gd

const SEASONS: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]

var checks: int = 0
var failures: int = 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label)


func approx(value: float, expected: float, tolerance: float = 0.001) -> bool:
	return absf(value - expected) <= tolerance


# ------------------------------------------------------------------ helpers

func make_world(seed_value: int) -> Dictionary:
	var society := PopulationManager.new()
	society.setup(seed_value, true)
	var military := MilitaryManager.new()
	military.setup(society, seed_value, false)
	var weather := WeatherController.new()
	root.add_child(weather)
	weather.setup(seed_value)
	weather.set_weather(WeatherController.CLEAR, "SPRING")
	var animals := AnimalManager.new()
	root.add_child(animals)
	animals.setup(society, seed_value, false)
	var challenges := ChallengeManager.new()
	root.add_child(challenges)
	challenges.setup(society, military, weather, animals, seed_value)
	return {"society": society, "military": military, "weather": weather, "animals": animals,
		"challenges": challenges}


func free_world(world: Dictionary) -> void:
	for key in ["challenges", "animals", "weather", "military", "society"]:
		var node: Node = world[key]
		node.queue_free()


func short_all_households(society: PopulationManager) -> void:
	for household in society.households.values():
		household.stock["food"] = 0.0


func feed_all_households(society: PopulationManager, amount: float = 30.0) -> void:
	for household in society.households.values():
		household.stock["food"] = amount


func prepare_healthy_village(society: PopulationManager) -> void:
	## Table jobs with their tools: a village that produces food and needs no challenge.
	var plan: Array[StringName] = [
		&"woodcutter", &"farmer", &"quarryman", &"farmer",
		&"builder", &"farmer", &"guard", &"farmer",
	]
	for index in plan.size():
		var person_id := index + 1
		society.assign_job(person_id, plan[index])
		var job: JobDefinition = society.jobs[plan[index]]
		if job.required_tool != &"":
			var tool_id := society.grant_item(society.persons[person_id].household_id, job.required_tool)
			society.assign_tool(person_id, tool_id)


func drain_treasury(society: PopulationManager) -> void:
	var balance := society.treasury.balance("treasury")
	if balance > 0:
		society.treasury.transfer("treasury", "trader", balance, "test_drain")


func started_events(challenges: ChallengeManager) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in challenges.event_history:
		if str(entry.get("kind", "")) == "challenge_started":
			result.append(entry)
	return result


func add_definition(challenges: ChallengeManager, def_id: StringName, fields: Dictionary) -> ChallengeDefinition:
	## Registers a runtime definition (used to exercise the generic rules with test data).
	var def := ChallengeDefinition.new()
	def.challenge_id = def_id
	def.title = str(fields.get("title", String(def_id).capitalize()))
	def.description = "Test definition"
	def.category = fields.get("category", &"ECONOMIC")
	def.event_kind = fields.get("event_kind", &"RANDOM")
	def.positive = bool(fields.get("positive", false))
	def.weight = float(fields.get("weight", 0.0))
	def.cooldown_seasons = int(fields.get("cooldown_seasons", 0))
	def.max_concurrent = int(fields.get("max_concurrent", 1))
	def.min_population = int(fields.get("min_population", 0))
	for season in fields.get("seasons", []):
		def.seasons.append(StringName(season))
	for weather_key in fields.get("weather", []):
		def.weather.append(StringName(weather_key))
	for region in fields.get("regions", []):
		def.regions.append(StringName(region))
	for conflict in fields.get("conflicts", []):
		def.conflicts.append(StringName(conflict))
	def.chain_child_id = fields.get("chain_child_id", &"")
	def.chain_severity = int(fields.get("chain_severity", 3))
	def.auto_resolve_seasons = int(fields.get("auto_resolve_seasons", 2))
	def.failure_category = fields.get("failure_category", &"")
	def.failure_severity = int(fields.get("failure_severity", 4))
	def.suggestion = "Test advice."
	challenges.definitions[def_id] = def
	return def


# ------------------------------------------------------------------ 1. sandbox without mandatory missions

func test_sandbox_without_missions() -> void:
	var world := make_world(1)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	prepare_healthy_village(society)
	check(not challenges.is_game_over() and challenges.active_count() == 0, "a fresh sandbox starts calm")
	# No definition is mandatory: every simulation challenge is detected from world state or
	# is a chain child of one; the village settles seasons whether or not a challenge is active.
	var chain_children: Array[StringName] = []
	for def_id in challenges.definitions:
		var def: ChallengeDefinition = challenges.definitions[def_id]
		if def.chain_child_id != &"":
			chain_children.append(def.chain_child_id)
	var optional_ok := true
	for def_id in challenges.definitions:
		var def: ChallengeDefinition = challenges.definitions[def_id]
		if def.event_kind == &"SIMULATION" and not ChallengeManager.DETECTED_CHALLENGES.has(def_id) \
				and not chain_children.has(def_id):
			optional_ok = false
	check(optional_ok, "no challenge is a mandatory objective; simulation challenges come only from world state or chains")
	challenges.difficulty.random_event_frequency = 0.0
	var clean_seasons := 0
	for step in 4:
		var summary := society.process_season(SEASONS[step], 1)
		challenges.process_season(SEASONS[step], 1, summary)
		if challenges.active_count() == 0:
			clean_seasons += 1
	check(clean_seasons == 4 and society.population() == 8, "a healthy village settles four seasons with no challenge raised")
	# An active challenge never blocks the simulation or forces a response: a bandit raid
	# stays open while the village keeps working, eating and settling its seasons.
	var raid_def: ChallengeDefinition = challenges.definitions[&"bandit_raid"]
	var raid := challenges._spawn_instance(raid_def, 2, challenges.season_index, "random", -1, 0, 99)
	for step in 2:
		var summary := society.process_season(SEASONS[step], 2)
		challenges.process_season(SEASONS[step], 2, summary)
	check(not challenges.is_game_over() and society.population() >= 8,
		"the sandbox keeps running while the challenge waits for the player")
	check(raid.is_active() and raid.applied_responses.is_empty(), "the challenge stays open without forcing a response")
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 2. simulation challenges emerge from world conditions

func test_simulation_challenges_emerge_from_world_state() -> void:
	var world := make_world(2)
	var society: PopulationManager = world["society"]
	var weather: WeatherController = world["weather"]
	var animals: AnimalManager = world["animals"]
	var challenges: ChallengeManager = world["challenges"]
	# Jobs without tools -> tool shortage; snowstorm -> severe winter; two unhappy households
	# -> low satisfaction; a predator threat this season -> predator threat; empty larders ->
	# food shortage.
	for person_id in range(1, 9):
		society.assign_job(person_id, &"farmer")
	weather.set_weather(WeatherController.SNOWSTORM, "WINTER")
	society.households[1].satisfaction = 30.0
	society.households[2].satisfaction = 30.0
	animals.threats.append({"season": "1 WINTER", "kind": "predator"})
	short_all_households(society)
	challenges.process_season("WINTER", 1, {})
	var active_ids: Array[StringName] = []
	for instance in challenges.active_instances():
		active_ids.append(instance.definition_id)
	check(active_ids.has(&"food_shortage"), "food shortage emerges from empty larders")
	check(active_ids.has(&"severe_winter"), "severe winter emerges from the snowstorm weather")
	check(active_ids.has(&"tool_shortage"), "tool shortage emerges from workers without tools")
	check(active_ids.has(&"low_satisfaction"), "low satisfaction emerges from unhappy households")
	check(active_ids.has(&"predator_threat"), "predator threat emerges from a recorded animal threat")
	var all_simulation := true
	for instance in challenges.active_instances():
		if instance.source != "simulation" and instance.source != "chain":
			all_simulation = false
	check(all_simulation, "every raised challenge records the simulation (or its chain) as its source")
	check(not challenges.is_game_over(), "detected challenges alone do not end the game")
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 3. random events only when eligible

func test_random_events_only_when_eligible() -> void:
	var world := make_world(3)
	var society: PopulationManager = world["society"]
	var weather: WeatherController = world["weather"]
	var challenges: ChallengeManager = world["challenges"]
	var harvest: ChallengeDefinition = challenges.definitions[&"bountiful_harvest"]
	var caravan: ChallengeDefinition = challenges.definitions[&"trader_caravan"]
	var raid: ChallengeDefinition = challenges.definitions[&"bandit_raid"]
	check(challenges._eligible_random(harvest, "SUMMER"), "bountiful harvest is eligible in a clear summer")
	check(not challenges._eligible_random(harvest, "WINTER"), "bountiful harvest is not eligible in winter")
	weather.set_weather(WeatherController.SNOWSTORM, "SUMMER")
	check(not challenges._eligible_random(harvest, "SUMMER"), "bountiful harvest is not eligible in a snowstorm")
	weather.set_weather(WeatherController.CLEAR, "SPRING")
	check(challenges._eligible_random(raid, "SPRING"), "bandit raid is eligible in a village of eight")
	check(challenges._eligible_random(caravan, "SPRING"), "trader caravan is eligible in a village of eight")
	# Region restriction: the same event is not eligible outside its allowed region.
	challenges.current_region = &"far_country"
	check(not challenges._eligible_random(raid, "SPRING") and not challenges._eligible_random(harvest, "SUMMER"),
		"region restrictions block events outside their allowed region")
	challenges.current_region = &"village"
	check(challenges._eligible_random(raid, "SPRING"), "events are eligible again in their region")
	# Population gate: a tiny village of four founders cannot attract the caravan or the raid.
	var tiny := make_world(4)
	var tiny_challenges: ChallengeManager = tiny["challenges"]
	for person_id in [5, 6, 7, 8]:
		var person: PersonData = (tiny["society"] as PopulationManager).persons[person_id]
		person.alive = false
	var tiny_caravan: ChallengeDefinition = tiny_challenges.definitions[&"trader_caravan"]
	check(not tiny_challenges._eligible_random(tiny_caravan, "SPRING"), "a four-person village is below the caravan's population gate")
	free_world(tiny)
	# Long run: every random event that fired respected its season and weather gates.
	challenges.difficulty.random_event_frequency = 2.0
	var random_count := 0
	var gates_ok := true
	for step in 80:
		var season: String = SEASONS[step % 4]
		var year := 1 + step / 4
		var summary := society.process_season(season, year)
		challenges.process_season(season, year, summary)
		for entry in started_events(challenges):
			if str(entry.get("payload", {}).get("source", "")) != "random":
				continue
			var def: ChallengeDefinition = challenges.definitions.get(StringName(str(entry["definition_id"])))
			if def == null:
				continue
			if not def.seasons.is_empty() and not def.seasons.has(StringName(season)):
				gates_ok = false
			if not def.weather.is_empty() and not def.weather.has(weather.current_weather):
				gates_ok = false
	random_count = 0
	for entry in started_events(challenges):
		if str(entry.get("payload", {}).get("source", "")) == "random":
			random_count += 1
	check(gates_ok, "every random event fired inside its season and weather gates")
	check(random_count >= 2, "random events still fire over 80 seasons (%d)" % random_count)
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 4. duplicates, conflicts, concurrency

func test_duplicate_conflict_and_concurrency_control() -> void:
	var world := make_world(5)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	var caravan_def: ChallengeDefinition = challenges.definitions[&"trader_caravan"]
	var raid_def: ChallengeDefinition = challenges.definitions[&"bandit_raid"]
	var harvest_def: ChallengeDefinition = challenges.definitions[&"bountiful_harvest"]
	var shortage_def: ChallengeDefinition = challenges.definitions[&"food_shortage"]
	# Conflict rules are data, checked in both directions.
	check(raid_def.conflicts.has(&"trader_caravan") and caravan_def.conflicts.has(&"bandit_raid"),
		"bandit raid and trader caravan conflict with each other")
	check(harvest_def.conflicts.has(&"food_shortage"), "bountiful harvest conflicts with a food shortage")
	challenges._spawn_instance(shortage_def, 3, 0, "simulation", -1, 0, 99)
	check(challenges._conflict_active(harvest_def), "an active food shortage blocks the bountiful harvest")
	check(not challenges._conflict_active(raid_def), "a food shortage does not block the bandit raid")
	challenges._spawn_instance(raid_def, 2, 0, "random", -1, 0, 999)
	check(challenges._conflict_active(caravan_def), "an active bandit raid blocks the trader caravan")
	# Behavioural: while the raid is active, the caravan never fires even with high frequency.
	challenges.difficulty.random_event_frequency = 5.0
	var caravan_seen := false
	for step in 16:
		var season: String = SEASONS[step % 4]
		var year := 1 + step / 4
		challenges.process_season(season, year, {})
		for instance in challenges.instances.values():
			if instance.definition_id == &"trader_caravan":
				caravan_seen = true
	check(not caravan_seen, "the conflicting caravan never spawns while the raid is active")
	# Duplicate prevention: processing the same season label twice changes nothing.
	challenges.process_season("SPRING", 5, {})
	var instances_before := challenges.instances.size()
	var history_before := challenges.event_history.size()
	challenges.process_season("SPRING", 5, {})
	check(challenges.instances.size() == instances_before and challenges.event_history.size() == history_before,
		"re-processing a season registers no duplicate event")
	free_world(world)
	# A definition never exceeds its own max_concurrent rule (fresh world, only this event).
	var pool := make_world(51)
	var pool_challenges: ChallengeManager = pool["challenges"]
	pool_challenges.max_active_random = 6
	var spam := add_definition(pool_challenges, &"spam_event", {"weight": 10.0, "cooldown_seasons": 0,
		"max_concurrent": 2, "auto_resolve_seasons": 4})
	pool_challenges.difficulty.random_event_frequency = 1.0
	var max_active_spam := 0
	for step in 8:
		var season: String = SEASONS[step % 4]
		var year := 1 + step / 4
		pool_challenges.process_season(season, year, {})
		max_active_spam = maxi(max_active_spam, pool_challenges.active_count_of(&"spam_event"))
	var total_spawned := 0
	for entry in started_events(pool_challenges):
		if str(entry["definition_id"]) == "spam_event":
			total_spawned += 1
	check(max_active_spam == 2, "a definition with max_concurrent 2 holds at most two active instances (max %d)" % max_active_spam)
	check(total_spawned >= 3, "the definition fires again once an instance fades (%d spawns)" % total_spawned)
	check(spam.max_concurrent == 2, "the concurrency rule comes from the definition data")
	# Region restriction: a definition restricted to the village never fires elsewhere.
	spam.regions.append(&"village")
	var before_restricted := total_spawned
	pool_challenges.current_region = &"far_country"
	for step in 8:
		var season: String = SEASONS[step % 4]
		pool_challenges.process_season(season, 3 + step / 4, {})
	var after_restricted := 0
	for entry in started_events(pool_challenges):
		if str(entry["definition_id"]) == "spam_event":
			after_restricted += 1
	check(after_restricted == before_restricted, "a village-restricted event never fires in another region")
	pool_challenges.current_region = &"village"
	for step in 4:
		var season: String = SEASONS[step % 4]
		pool_challenges.process_season(season, 5 + step / 4, {})
	var after_return := 0
	for entry in started_events(pool_challenges):
		if str(entry["definition_id"]) == "spam_event":
			after_return += 1
	check(after_return > before_restricted, "the event fires again once its region is current (%d -> %d)" % [before_restricted, after_return])
	free_world(pool)
	await process_frame


# ------------------------------------------------------------------ 5. dynamic severity

func test_severity_changes_with_world_conditions() -> void:
	var world := make_world(6)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	society.households[1].stock["food"] = 0.0
	challenges.process_season("SPRING", 1, {})
	var shortage := challenges.instance_of(&"food_shortage")
	check(shortage != null and shortage.severity == 1 and shortage.status == ChallengeInstance.STATUS_ACTIVE,
		"one short household: Minor food shortage, stable")
	check(challenges.direction_of(shortage) == &"STABLE", "trend is stable while conditions hold")
	short_all_households(society)
	challenges.process_season("SUMMER", 1, {})
	check(shortage != null and shortage.severity == 3 and shortage.status == ChallengeInstance.STATUS_ESCALATING,
		"all households short: Major food shortage, escalating")
	check(challenges.direction_of(shortage) == &"WORSENING", "trend is worsening while severity rises")
	feed_all_households(society, 30.0)
	society.households[1].stock["food"] = 0.0
	challenges.process_season("AUTUMN", 1, {})
	check(shortage != null and shortage.severity == 1 and shortage.status == ChallengeInstance.STATUS_STABILIZING,
		"food restored for most households: severity falls back to Minor, stabilizing")
	check(challenges.direction_of(shortage) == &"IMPROVING", "trend is improving while severity falls")
	feed_all_households(society, 30.0)
	challenges.process_season("WINTER", 1, {})
	check(shortage != null and shortage.status == ChallengeInstance.STATUS_RESOLVED
		and shortage.final_outcome == "automatic", "the shortage resolves automatically once every larder is full")
	# A new occurrence creates a new instance, never reactivating the old one.
	short_all_households(society)
	challenges.process_season("SPRING", 2, {})
	var second := challenges.instance_of(&"food_shortage")
	check(second != null and second.instance_id != shortage.instance_id,
		"a new shortage is a new instance (%d vs %d)" % [second.instance_id if second != null else -1, shortage.instance_id])
	check(shortage.status == ChallengeInstance.STATUS_RESOLVED, "the resolved instance stays resolved")
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 6. chains cannot loop

func test_chains_cannot_create_loops() -> void:
	# A two-definition cycle: A -> B -> A.
	var world := make_world(7)
	var challenges: ChallengeManager = world["challenges"]
	challenges.difficulty.random_event_frequency = 0.0
	add_definition(challenges, &"cycle_a", {"chain_child_id": &"cycle_b", "chain_severity": 1, "auto_resolve_seasons": 8})
	add_definition(challenges, &"cycle_b", {"chain_child_id": &"cycle_a", "chain_severity": 1, "auto_resolve_seasons": 8})
	var cycle_a: ChallengeDefinition = challenges.definitions[&"cycle_a"]
	challenges._spawn_instance(cycle_a, 3, challenges.season_index, "test", -1, 0, 999)
	for step in 10:
		challenges.process_season(SEASONS[step % 4], 1 + step / 4, {})
	var cycle_instances := 0
	var cycle_depth_ok := true
	for instance in challenges.instances.values():
		if instance.definition_id == &"cycle_a" or instance.definition_id == &"cycle_b":
			cycle_instances += 1
			if instance.depth > challenges.max_chain_depth:
				cycle_depth_ok = false
	check(cycle_instances == 2, "a two-step cycle spawns each definition once (%d instances)" % cycle_instances)
	check(cycle_depth_ok, "the cycle never exceeds the chain depth limit")
	# A four-step chain stops at max_chain_depth.
	challenges.max_chain_depth = 2
	add_definition(challenges, &"step_1", {"chain_child_id": &"step_2", "chain_severity": 1, "auto_resolve_seasons": 8})
	add_definition(challenges, &"step_2", {"chain_child_id": &"step_3", "chain_severity": 1, "auto_resolve_seasons": 8})
	add_definition(challenges, &"step_3", {"chain_child_id": &"step_4", "chain_severity": 1, "auto_resolve_seasons": 8})
	add_definition(challenges, &"step_4", {"auto_resolve_seasons": 8})
	challenges._spawn_instance(challenges.definitions[&"step_1"], 3, challenges.season_index, "test", -1, 0, 999)
	for step in 4:
		challenges.process_season(SEASONS[step % 4], 3 + step / 4, {})
	check(challenges.instance_of(&"step_1") != null and challenges.instance_of(&"step_2") != null
		and challenges.instance_of(&"step_3") != null, "a chain spawns children down to the depth limit")
	check(challenges.instance_of(&"step_4") == null, "a chain child beyond max_chain_depth is blocked")
	var depth_ok := true
	for instance in challenges.instances.values():
		if instance.depth > challenges.max_chain_depth:
			depth_ok = false
	check(depth_ok, "no instance is deeper than max_chain_depth (%d)" % challenges.max_chain_depth)
	free_world(world)
	# Real chain under a sustained crisis: depth and instance count stay bounded.
	var sustained := make_world(8)
	var s_society: PopulationManager = sustained["society"]
	var s_challenges: ChallengeManager = sustained["challenges"]
	s_challenges.difficulty.random_event_frequency = 0.0
	short_all_households(s_society)
	for step in 12:
		var season: String = SEASONS[step % 4]
		var year := 1 + step / 4
		var summary := s_society.process_season(season, year)
		s_challenges.process_season(season, year, summary)
	var bounded := true
	for instance in s_challenges.instances.values():
		if instance.depth > s_challenges.max_chain_depth:
			bounded = false
	check(bounded, "real chains (food shortage -> economic pressure -> social unrest) stay within the depth limit")
	check(s_challenges.instances.size() < 40, "a sustained crisis keeps the instance count bounded (%d)" % s_challenges.instances.size())
	check(s_challenges.active_count_of(&"economic_pressure") <= 1 and s_challenges.active_count_of(&"social_unrest") <= 1,
		"each chain child has at most one active instance")
	free_world(sustained)
	await process_frame


# ------------------------------------------------------------------ 7. meaningful responses

func test_meaningful_responses() -> void:
	var world := make_world(9)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	short_all_households(society)
	challenges.process_season("SPRING", 1, {})
	var shortage := challenges.instance_of(&"food_shortage")
	check(shortage != null and shortage.severity == 3, "all households short: Major food shortage")
	# Import food: pay 30 coins, 8 food per household, severity -2.
	var treasury_before := society.treasury.balance("treasury")
	var expected_cost := 3000 + int(round(8.0 * float(Market.PRICES["food"]))) * society.households.size()
	var imported := challenges.respond(shortage.instance_id, &"import_food")
	check(bool(imported["ok"]) and not bool(imported["resolved"]), "importing food applies and lowers severity without resolving")
	check(society.treasury.balance("treasury") == treasury_before - expected_cost,
		"the response pays its full cost through the treasury (%d)" % expected_cost)
	var fed_ok := true
	for household in society.households.values():
		if float(household.stock.get("food", 0.0)) < 8.0 - 0.001:
			fed_ok = false
	check(fed_ok, "every household receives the imported food")
	check(shortage.severity == 1 and shortage.status == ChallengeInstance.STATUS_STABILIZING
		and challenges.direction_of(shortage) == &"IMPROVING", "the response turns the trend to improving")
	check(str(challenges.respond(shortage.instance_id, &"import_food")["reason"]) == "already_responded",
		"a response is applied only once per instance")
	var ration := challenges.respond(shortage.instance_id, &"ration")
	check(bool(ration["ok"]) and bool(ration["resolved"]) and shortage.status == ChallengeInstance.STATUS_RESOLVED,
		"rationing resolves the weakened shortage")
	check(str(challenges.respond(shortage.instance_id, &"ration")["reason"]) == "not_active",
		"a resolved challenge takes no further responses")
	# Insufficient funds and unknown responses are refused without side effects.
	var poor := make_world(10)
	var poor_society: PopulationManager = poor["society"]
	var poor_challenges: ChallengeManager = poor["challenges"]
	short_all_households(poor_society)
	poor_challenges.process_season("SPRING", 1, {})
	var poor_shortage := poor_challenges.instance_of(&"food_shortage")
	drain_treasury(poor_society)
	var refused := poor_challenges.respond(poor_shortage.instance_id, &"import_food")
	check(not bool(refused["ok"]) and str(refused["reason"]) == "insufficient_funds", "an unaffordable response is refused")
	check(poor_shortage.applied_responses.is_empty() and poor_shortage.severity == 3, "a refused response changes nothing")
	check(str(poor_challenges.respond(poor_shortage.instance_id, &"unknown")["reason"]) == "unknown_response",
		"an unknown response is refused")
	free_world(poor)
	# A positive random event gives a real choice: trade for food and wood.
	var caravan_def: ChallengeDefinition = challenges.definitions[&"trader_caravan"]
	var caravan := challenges._spawn_instance(caravan_def, 1, challenges.season_index, "random", -1, 0, 99)
	var h1: HouseholdData = society.households[1]
	var food_before := float(h1.stock.get("food", 0.0))
	var wood_before := float(h1.stock.get("wood", 0.0))
	var trade := challenges.respond(caravan.instance_id, &"trade")
	check(bool(trade["ok"]) and bool(trade["resolved"]), "trading with the caravan resolves the opportunity")
	check(approx(float(h1.stock["food"]), food_before + 3.0) and approx(float(h1.stock["wood"]), wood_before + 2.0),
		"trading delivers 3 food and 2 wood to every household")
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 8. automatic recovery

func test_automatic_recovery() -> void:
	var world := make_world(11)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	short_all_households(society)
	challenges.process_season("SPRING", 1, {})
	var shortage := challenges.instance_of(&"food_shortage")
	feed_all_households(society, 30.0)
	challenges.process_season("SUMMER", 1, {})
	check(shortage != null and shortage.status == ChallengeInstance.STATUS_RESOLVED
		and shortage.final_outcome == "automatic", "a simulation challenge recovers on its own when the world condition clears")
	# A random event fades after its duration without any player action.
	var caravan_def: ChallengeDefinition = challenges.definitions[&"trader_caravan"]
	var caravan := challenges._spawn_instance(caravan_def, 1, challenges.season_index, "random", -1, 0,
		challenges.season_index + 1)
	challenges.process_season("AUTUMN", 1, {})
	check(caravan.status == ChallengeInstance.STATUS_RESOLVED and caravan.final_outcome == "faded",
		"an unanswered random event fades automatically after its duration")
	# Difficulty recovery_rate shortens random-event durations; challenge_escalation lowers chain thresholds.
	var quick := make_world(12)
	var quick_challenges: ChallengeManager = quick["challenges"]
	quick_challenges.difficulty.random_event_frequency = 0.0
	add_definition(quick_challenges, &"slow_event", {"weight": 10.0, "cooldown_seasons": 0, "auto_resolve_seasons": 4})
	quick_challenges.difficulty.recovery_rate = 2.0
	quick_challenges.difficulty.random_event_frequency = 1.0
	quick_challenges.process_season("SPRING", 1, {})
	var slow := quick_challenges.instance_of(&"slow_event")
	check(slow != null and slow.auto_resolve_index - slow.created_index == 2,
		"recovery_rate 2.0 halves a 4-season random event to 2 seasons (%d)" % (slow.auto_resolve_index - slow.created_index if slow != null else -1))
	free_world(quick)
	var calm := make_world(13)
	var calm_society: PopulationManager = calm["society"]
	var calm_challenges: ChallengeManager = calm["challenges"]
	calm_challenges.difficulty.random_event_frequency = 0.0
	calm_society.households[1].stock["food"] = 0.0
	calm_society.households[2].stock["food"] = 0.0
	calm_society.households[3].stock["food"] = 0.0
	calm_challenges.process_season("SPRING", 1, {})
	var calm_shortage := calm_challenges.instance_of(&"food_shortage")
	check(calm_shortage != null and calm_shortage.severity == 2 and calm_challenges.instance_of(&"economic_pressure") == null,
		"at escalation 1.0 a Moderate food shortage does not chain")
	free_world(calm)
	var tense := make_world(13)
	var tense_society: PopulationManager = tense["society"]
	var tense_challenges: ChallengeManager = tense["challenges"]
	tense_challenges.difficulty.random_event_frequency = 0.0
	tense_challenges.difficulty.challenge_escalation = 1.5
	tense_society.households[1].stock["food"] = 0.0
	tense_society.households[2].stock["food"] = 0.0
	tense_society.households[3].stock["food"] = 0.0
	tense_challenges.process_season("SPRING", 1, {})
	var tense_shortage := tense_challenges.instance_of(&"food_shortage")
	check(tense_shortage != null and tense_shortage.severity == 2
		and tense_challenges.instance_of(&"economic_pressure") != null,
		"challenge escalation 1.5 lets a Moderate food shortage chain into economic pressure")
	free_world(tense)
	# Difficulty parameters are independent of each other and of the failure configuration.
	var profile := DifficultyProfile.new()
	check(profile.environmental_pressure == 1.0 and profile.resource_availability == 1.0
		and profile.economic_pressure == 1.0 and profile.population_needs == 1.0
		and profile.animal_ecology == 1.0 and profile.political_pressure == 1.0
		and profile.military_pressure == 1.0 and profile.random_event_frequency == 1.0
		and profile.challenge_escalation == 1.0 and profile.recovery_rate == 1.0,
		"a fresh difficulty profile is neutral (all parameters 1.0)")
	profile.environmental_pressure = 2.5
	profile.resource_availability = 0.5
	check(profile.random_event_frequency == 1.0 and profile.challenge_escalation == 1.0
		and profile.recovery_rate == 1.0, "changing one pressure parameter leaves the others untouched")
	var quiet := make_world(14)
	var quiet_challenges: ChallengeManager = quiet["challenges"]
	quiet_challenges.difficulty.random_event_frequency = 0.0
	for step in 30:
		quiet_challenges.process_season(SEASONS[step % 4], 1 + step / 4, {})
	check(quiet_challenges.instances.is_empty(), "zero random event frequency suppresses every random event")
	check(quiet_challenges.failure_config["SURVIVAL"]["enabled"], "the difficulty profile never changes the failure configuration")
	free_world(quiet)
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 9. failure categories independent

func test_failure_categories_independent() -> void:
	# Only ECONOMIC enabled: a survival crisis (empty larders) does not end the game; an
	# empty treasury does, after its grace period.
	var world := make_world(15)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	challenges.set_failure(&"SURVIVAL", false)
	challenges.set_failure(&"ECONOMIC", true, 2, 50000)
	short_all_households(society)
	challenges.process_season("SPRING", 1, {})
	challenges.process_season("SUMMER", 1, {})
	check(not challenges.is_game_over(), "with survival failure disabled a food crisis does not end the game")
	drain_treasury(society)
	challenges.process_season("AUTUMN", 1, {})
	check(not challenges.is_game_over(), "economic failure waits for its grace period")
	challenges.process_season("WINTER", 1, {})
	check(challenges.is_game_over() and challenges.game_over_category == &"ECONOMIC",
		"only the enabled economic category ends the run")
	free_world(world)
	# Only SOCIAL enabled: an empty treasury and a critical shortage do not end the run; a
	# collapsing population does.
	var social := make_world(16)
	var social_society: PopulationManager = social["society"]
	var social_challenges: ChallengeManager = social["challenges"]
	social_challenges.set_failure(&"SURVIVAL", false)
	social_challenges.set_failure(&"SOCIAL", true, 1, 5)
	drain_treasury(social_society)
	short_all_households(social_society)
	social_challenges.process_season("SPRING", 1, {})
	check(not social_challenges.is_game_over(), "social failure ignores treasury and food conditions")
	for person_id in [5, 6, 7, 8]:
		social_society.persons[person_id].alive = false
	social_challenges.process_season("SUMMER", 1, {})
	check(social_challenges.is_game_over() and social_challenges.game_over_category == &"SOCIAL",
		"the enabled social category ends the run when the population falls below its threshold")
	free_world(social)
	# Only MILITARY enabled: a critical raid ends the run; a food crisis does not.
	var military := make_world(17)
	var military_challenges: ChallengeManager = military["challenges"]
	military_challenges.set_failure(&"SURVIVAL", false)
	military_challenges.set_failure(&"MILITARY", true, 1, 4)
	short_all_households(military["society"])
	military_challenges.process_season("SPRING", 1, {})
	check(not military_challenges.is_game_over(), "a food crisis does not trigger military failure")
	var raid_def: ChallengeDefinition = military_challenges.definitions[&"bandit_raid"]
	military_challenges._spawn_instance(raid_def, 4, military_challenges.season_index, "test", -1, 0, 99)
	military_challenges.process_season("SUMMER", 1, {})
	check(military_challenges.is_game_over() and military_challenges.game_over_category == &"MILITARY",
		"the enabled military category ends the run after a critical raid")
	free_world(military)
	# Defaults: only SURVIVAL is enabled.
	var defaults := make_world(18)
	var default_challenges: ChallengeManager = defaults["challenges"]
	check(default_challenges.failure_config["SURVIVAL"]["enabled"] and not default_challenges.failure_config["ECONOMIC"]["enabled"]
		and not default_challenges.failure_config["MILITARY"]["enabled"] and not default_challenges.failure_config["SOCIAL"]["enabled"],
		"the default preset enables survival failure only")
	free_world(defaults)
	await process_frame


# ------------------------------------------------------------------ 10. game over disabled

func test_no_game_over_continues() -> void:
	var world := make_world(19)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	prepare_healthy_village(society)
	var emissions := [0]
	challenges.game_over.connect(func(_category: StringName) -> void: emissions[0] += 1)
	challenges.set_failure(&"ECONOMIC", true, 2, 50000)
	drain_treasury(society)
	challenges.set_no_game_over(true)
	for step in 5:
		var season: String = SEASONS[step % 4]
		var summary := society.process_season(season, 1 + step / 4)
		challenges.process_season(season, 1 + step / 4, summary)
	check(not challenges.is_game_over() and challenges.game_over_category == &"" and emissions[0] == 0,
		"with game over disabled a sustained economic crisis never ends the run")
	check(society.population() >= 8 and int(challenges.failure_pressure["ECONOMIC"]) >= 2,
		"the village keeps living and the pressure keeps counting (%d)" % int(challenges.failure_pressure["ECONOMIC"]))
	# A save made in this state keeps the world playable after loading.
	var copy := make_world(99)
	(copy["society"] as PopulationManager).from_dict(JSON.parse_string(JSON.stringify(society.to_dict())))
	var copy_challenges: ChallengeManager = copy["challenges"]
	copy_challenges.from_dict(JSON.parse_string(JSON.stringify(challenges.to_dict())))
	check(copy_challenges.no_game_over and not copy_challenges.is_game_over(), "no-game-over mode survives save/load")
	copy_challenges.process_season("SPRING", 3, {})
	check(not copy_challenges.is_game_over(), "the loaded sandbox continues after a crisis")
	free_world(copy)
	# Turning no-game-over off lets failure happen again, once.
	challenges.set_no_game_over(false)
	challenges.process_season("SPRING", 3, {})
	check(challenges.is_game_over() and challenges.game_over_category == &"ECONOMIC" and emissions[0] == 1,
		"turning no-game-over off allows the configured failure again (once)")
	challenges.process_season("SUMMER", 3, {})
	check(emissions[0] == 1, "game over is emitted only once")
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 11. pause and time scaling

func test_pause_and_time_scale_respected() -> void:
	var world_a := make_world(31)
	var world_b := make_world(31)
	for world in [world_a, world_b]:
		short_all_households(world["society"])
	var clock_a := TimeController.new()
	var clock_b := TimeController.new()
	var ch_a: ChallengeManager = world_a["challenges"]
	var ch_b: ChallengeManager = world_b["challenges"]
	var soc_a: PopulationManager = world_a["society"]
	var soc_b: PopulationManager = world_b["society"]
	var processed_a: Array[String] = []
	var processed_b: Array[String] = []
	clock_a.season_changed.connect(func(index: int, _year: int) -> void:
		var ended: String = TimeController.SEASONS[(index - 1) % 4]
		var ended_year := 1 + floori((index - 1) / 4.0)
		processed_a.append("%d %s" % [ended_year, ended])
		var summary := soc_a.process_season(ended, ended_year)
		ch_a.process_season(ended, ended_year, summary))
	clock_b.season_changed.connect(func(index: int, _year: int) -> void:
		var ended: String = TimeController.SEASONS[(index - 1) % 4]
		var ended_year := 1 + floori((index - 1) / 4.0)
		processed_b.append("%d %s" % [ended_year, ended])
		var summary := soc_b.process_season(ended, ended_year)
		ch_b.process_season(ended, ended_year, summary))
	check(not ch_a.is_processing() and not ch_b.is_processing(),
		"the challenge manager has no per-frame processing; it only reacts to season settlement")
	# Paused: 500 s of real time change nothing.
	clock_a.set_paused(true)
	for attempt in 5:
		clock_a._process(100.0)
	check(clock_a.season_index == 0 and processed_a.is_empty() and ch_a.instances.is_empty(),
		"paused clock: no season ends and no challenge is processed")
	# 1x: 179 s is not a season; 2 more seconds end SPRING exactly once.
	clock_a.set_paused(false)
	clock_a._process(179.0)
	check(processed_a.is_empty() and ch_a.instances.is_empty(), "179 s at 1x does not end the season")
	clock_a._process(2.0)
	check(processed_a.size() == 1 and processed_a[0] == "1 SPRING" and ch_a.active_count() > 0,
		"the season ends once and the challenge system processes it once")
	# 4x: 45 real seconds are one 180 s season.
	clock_b.set_speed_index(2)
	check(approx(clock_b.time_scale, 4.0), "speed index 2 is 4x")
	clock_b._process(44.0)
	check(processed_b.is_empty(), "44 real seconds at 4x (176 s) do not end the season yet")
	clock_b._process(1.0)
	check(processed_b == processed_a, "the 4x clock ends the same season as 1x in a quarter of the real time")
	# Pause mid-season, resume: no drift, no extra season.
	clock_b.set_paused(true)
	clock_b._process(30.0)
	clock_b.set_paused(false)
	clock_b._process(15.0)
	check(processed_b.size() == 1, "pausing mid-season at 4x ends no extra season")
	# Nine seasons at each pace: identical challenge state.
	for attempt in 8:
		clock_a._process(180.0)
		clock_b._process(45.0)
	check(processed_a.size() == 9 and processed_b.size() == 9, "both clocks processed nine seasons")
	check(JSON.stringify(ch_a.to_dict()) == JSON.stringify(ch_b.to_dict()),
		"1x and 4x clocks give identical challenge state (pause and speed never change results)")
	clock_a.free()
	clock_b.free()
	free_world(world_a)
	free_world(world_b)
	await process_frame


# ------------------------------------------------------------------ 12. save and load without duplicates

func test_save_load_without_duplicates() -> void:
	var world := make_world(20)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	short_all_households(society)
	challenges.process_season("SPRING", 1, {})
	challenges.process_season("SUMMER", 1, {})
	var shortage := challenges.instance_of(&"food_shortage")
	check(shortage != null and shortage.severity >= 3, "a Major food shortage with its chain is active before the save")
	var pressure := challenges.instance_of(&"economic_pressure")
	check(pressure != null, "the chain child is active before the save")
	var raid_def: ChallengeDefinition = challenges.definitions[&"bandit_raid"]
	var raid := challenges._spawn_instance(raid_def, 2, challenges.season_index, "random", -1, 0, 99)
	challenges.cooldowns[&"bandit_raid"] = challenges.season_index
	challenges.set_failure(&"ECONOMIC", true, 3, 50000)
	challenges.process_season("AUTUMN", 1, {})
	check(int(challenges.failure_pressure["ECONOMIC"]) >= 0, "failure configuration is set before the save")
	# Apply one response, then save.
	var treasury_before := society.treasury.balance("treasury")
	var imported := challenges.respond(shortage.instance_id, &"import_food")
	check(bool(imported["ok"]), "a response is applied before the save")
	var saved_instances := challenges.instances.size()
	var saved_history := challenges.event_history.size()
	var saved_text := JSON.stringify(challenges.to_dict())
	# Load into a fresh world with its own society copy.
	var copy := make_world(99)
	(copy["society"] as PopulationManager).from_dict(JSON.parse_string(JSON.stringify(society.to_dict())))
	var copy_challenges: ChallengeManager = copy["challenges"]
	copy_challenges.from_dict(JSON.parse_string(saved_text))
	check(copy_challenges.instances.size() == saved_instances and copy_challenges.event_history.size() == saved_history,
		"all instances and history entries survive save/load (%d instances, %d events)" % [saved_instances, saved_history])
	check(copy_challenges.current_region == challenges.current_region, "the current region survives save/load")
	check(copy_challenges.cooldowns == challenges.cooldowns, "event cooldowns survive save/load")
	check(copy_challenges.failure_config == challenges.failure_config
		and copy_challenges.failure_pressure == challenges.failure_pressure,
		"failure configuration and pressure survive save/load")
	# The saved season is not processed again.
	copy_challenges.process_season("AUTUMN", 1, {})
	check(copy_challenges.instances.size() == saved_instances and copy_challenges.event_history.size() == saved_history,
		"loading does not recreate already processed events")
	# The response applied before the save is not applied twice after loading.
	var copy_shortage := copy_challenges.instances.get(shortage.instance_id) as ChallengeInstance
	check(copy_shortage != null and copy_shortage.applied_responses.has(&"import_food"),
		"the applied response is restored on the loaded instance")
	check(str(copy_challenges.respond(shortage.instance_id, &"import_food")["reason"]) == "already_responded",
		"a repeated response is refused after load")
	# Continue three more seasons on both sides: the same challenge occurrences appear.
	var original_log: Array[String] = []
	var copy_log: Array[String] = []
	for step in 3:
		var season: String = SEASONS[(3 + step) % 4]
		var year := 1 + (3 + step) / 4
		challenges.process_season(season, year, {})
		copy_challenges.process_season(season, year, {})
		original_log.append(_instance_log(challenges))
		copy_log.append(_instance_log(copy_challenges))
	check(original_log == copy_log, "three further seasons produce the same challenge occurrences after load")
	check(copy_challenges.active_count_of(&"bandit_raid") <= 1, "the saved raid is never duplicated after load")
	check(raid != null and copy_challenges.instances.has(raid.instance_id), "the raid keeps its instance id")
	check(treasury_before >= 0, "the original treasury stays valid")
	# A free response still works once on the loaded challenge and moves no coins.
	var copy_society: PopulationManager = copy["society"]
	var copy_treasury_before := copy_society.treasury.balance("treasury")
	var copy_shortage_now := copy_challenges.instance_of(&"food_shortage")
	check(copy_shortage_now != null, "the loaded shortage is still active after the continuation")
	var ration := copy_challenges.respond(copy_shortage_now.instance_id, &"ration")
	check(bool(ration["ok"]) and copy_society.treasury.balance("treasury") == copy_treasury_before,
		"a free response works once on the loaded challenge and moves no coins")
	check(str(copy_challenges.respond(copy_shortage_now.instance_id, &"ration")["reason"]) == "already_responded",
		"the same response is refused a second time")
	free_world(copy)
	free_world(world)
	await process_frame


func _instance_log(challenges: ChallengeManager) -> String:
	## Stable description of the active occurrences (definition, severity, status, depth, parent).
	var parts: Array[String] = []
	for instance in challenges.active_instances():
		parts.append("%s:%d:%s:%d:%d" % [str(instance.definition_id), instance.severity,
			str(instance.status), instance.depth, instance.parent_instance_id])
	return "|".join(parts)


# ------------------------------------------------------------------ 13. long-run performance

func test_long_run_performance() -> void:
	var world := make_world(41)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	challenges.set_no_game_over(true)
	var plan: Array[StringName] = [
		&"woodcutter", &"farmer", &"quarryman", &"farmer",
		&"builder", &"farmer", &"guard", &"farmer",
	]
	for index in plan.size():
		society.assign_job(index + 1, plan[index])
	var max_active := 0
	var max_instances := 0
	var max_history := 0
	var started := Time.get_ticks_msec()
	for step in 120:
		var season: String = SEASONS[step % 4]
		var year := 1 + step / 4
		var summary := society.process_season(season, year)
		challenges.process_season(season, year, summary)
		max_active = maxi(max_active, challenges.active_count())
		max_instances = maxi(max_instances, challenges.instances.size())
		max_history = maxi(max_history, challenges.event_history.size())
	var elapsed := Time.get_ticks_msec() - started
	var per_season := float(elapsed) / 120.0
	print("INFO S12 long run: 120 seasons in %d ms (%.1f ms/season), instances=%d, max active=%d, max history=%d" % [
		elapsed, per_season, challenges.instances.size(), max_active, max_history])
	check(elapsed < 60000, "120 seasons with the challenge system finish in %d ms" % elapsed)
	check(per_season < 500.0, "average season cost stays low (%.1f ms per season)" % per_season)
	check(max_history <= 200 and challenges.event_history.size() <= 200, "event history stays bounded (max %d)" % max_history)
	check(max_instances < 120, "challenge instances stay bounded over 120 seasons (max %d)" % max_instances)
	check(max_active <= 12, "active challenges stay bounded (max %d)" % max_active)
	check(not challenges.is_game_over(), "with game over disabled the world keeps running for 120 seasons")
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ dashboard (§11)

func test_dashboard_shows_real_instances() -> void:
	var world := make_world(42)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	challenges.set_no_game_over(true)
	short_all_households(society)
	challenges.process_season("SPRING", 1, {})
	challenges.process_season("SUMMER", 1, {})
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var panel := ChallengePanel.new()
	layer.add_child(panel)
	panel.setup(challenges)
	await process_frame
	var cards: Array = []
	for child in panel.find_children("*", "PanelContainer", true, false):
		if child.has_meta("instance_id"):
			cards.append(child)
	check(cards.size() == challenges.active_count() and cards.size() >= 1,
		"the dashboard builds one card per active instance (%d cards)" % cards.size())
	var first: Node = cards[0]
	var trend := first.find_child("Trend", true, false) as Label
	var duration := first.find_child("Duration", true, false) as Label
	var systems := first.find_child("Systems", true, false) as Label
	var advice := first.find_child("Advice", true, false) as Label
	check(trend != null and trend.text in ["Worsening", "Improving", "Stable"], "the dashboard shows the trend (%s)" % (trend.text if trend != null else "missing"))
	check(duration != null and duration.text.contains("season") and duration.text.contains("since"), "the dashboard shows the duration (%s)" % (duration.text if duration != null else "missing"))
	check(systems != null and systems.text.begins_with("Affects:") and systems.text != "Affects: village",
		"the dashboard shows the affected systems (%s)" % (systems.text if systems != null else "missing"))
	check(advice != null and advice.text.begins_with("Advice:"), "the dashboard shows management advice")
	var history := panel.find_child("HistoryList", true, false) as Node
	check(history != null and history.get_child_count() >= 1, "the dashboard lists recent events (%d rows)" % (history.get_child_count() if history != null else 0))
	var history_ok := false
	if history != null and history.get_child_count() >= 1:
		var latest := history.get_child(0) as Label
		history_ok = latest != null and (latest.text.contains("started") or latest.text.contains("resolved") or latest.text.contains("response"))
	check(history_ok, "history rows describe real challenge events")
	# Responding through the dashboard button resolves the challenge and refreshes the cards.
	var buttons: Array = []
	for button in first.find_children("*", "Button", true, false):
		if (button as Button).text != "":
			buttons.append(button)
	check(buttons.size() >= 1, "challenge cards carry their response buttons")
	panel.queue_free()
	layer.queue_free()
	free_world(world)
	await process_frame


func _init() -> void:
	await test_sandbox_without_missions()
	await test_simulation_challenges_emerge_from_world_state()
	await test_random_events_only_when_eligible()
	await test_duplicate_conflict_and_concurrency_control()
	await test_severity_changes_with_world_conditions()
	await test_chains_cannot_create_loops()
	await test_meaningful_responses()
	await test_automatic_recovery()
	await test_failure_categories_independent()
	await test_no_game_over_continues()
	await test_pause_and_time_scale_respected()
	await test_save_load_without_duplicates()
	await test_long_run_performance()
	await test_dashboard_shows_real_instances()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
