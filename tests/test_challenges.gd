extends SceneTree
## Headless checks for M05 Challenge System: definitions, simulation detection, dynamic
## severity, random events with eligibility and cooldowns, responses through the economy
## ledger, dependency chains and cycle guards, configurable failure with grace periods,
## difficulty, and idempotent save/load.
## Run: godot --headless --path . --script res://tests/test_challenges.gd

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


func season_index_of(label: String) -> int:
	var parts := label.split(" ")
	if parts.size() != 2:
		return -1
	return (int(parts[0]) - 1) * 4 + maxi(SEASONS.find(parts[1]), 0)


func drain_treasury(society: PopulationManager) -> void:
	var balance := society.treasury.balance("treasury")
	if balance > 0:
		society.treasury.transfer("treasury", "trader", balance, "test_drain")


func short_all_households(society: PopulationManager) -> void:
	for household in society.households.values():
		household.stock["food"] = 0.0


func feed_all_households(society: PopulationManager, amount: float = 30.0) -> void:
	for household in society.households.values():
		household.stock["food"] = amount


func started_events(challenges: ChallengeManager) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in challenges.event_history:
		if str(entry.get("kind", "")) == "challenge_started":
			result.append(entry)
	return result


# ------------------------------------------------------------------ 1. definitions and clean season

func test_definitions_and_clean_season() -> void:
	var world := make_world(1)
	var challenges: ChallengeManager = world["challenges"]
	check(challenges.definitions.size() == 10, "10 challenge definitions loaded (%d)" % challenges.definitions.size())
	check(ChallengeManager.CATEGORIES.size() == 8 and ChallengeManager.FAILURE_CATEGORIES.size() == 4,
		"eight challenge categories and four failure categories exist")
	var categories_ok := true
	var responses_ok := true
	for def_id in challenges.definitions:
		var def: ChallengeDefinition = challenges.definitions[def_id]
		if not ChallengeManager.CATEGORIES.has(def.category):
			categories_ok = false
		if def.responses.is_empty():
			responses_ok = false
	check(categories_ok, "every definition uses an official challenge category")
	check(responses_ok, "every definition offers at least one player response")
	check(challenges.failure_config["SURVIVAL"]["enabled"] and not challenges.failure_config["ECONOMIC"]["enabled"]
		and not challenges.failure_config["MILITARY"]["enabled"] and not challenges.failure_config["SOCIAL"]["enabled"],
		"default failure configuration enables survival only")
	check(not challenges.is_game_over() and challenges.active_count() == 0, "a fresh world starts with no challenges")
	var summary: Dictionary = {}
	challenges.process_season("SPRING", 1, summary)
	var simulation_started := false
	for instance in challenges.instances.values():
		var def := challenges.definition_of(instance)
		if def != null and def.event_kind == &"SIMULATION":
			simulation_started = true
	check(not simulation_started, "a healthy village raises no simulation challenges")
	check(int(summary.get("challenges_active", -1)) == challenges.active_count(), "season summary reports active challenges")
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 2. simulation detection and dynamic severity

func test_food_shortage_severity_and_auto_resolve() -> void:
	var world := make_world(2)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	society.households[1].stock["food"] = 0.0
	challenges.process_season("SPRING", 1, {})
	var instance := challenges.instance_of(&"food_shortage")
	check(instance != null and instance.severity == 1, "one short household raises a Minor food shortage")
	check(instance != null and instance.status == ChallengeInstance.STATUS_ACTIVE
		and instance.created_season == "1 SPRING", "challenge instance starts active with its season label")
	society.households[2].stock["food"] = 0.0
	society.households[3].stock["food"] = 0.0
	challenges.process_season("SUMMER", 1, {})
	check(instance != null and instance.severity == 2 and instance.status == ChallengeInstance.STATUS_ESCALATING,
		"more short households escalate the severity to Moderate")
	society.households[4].stock["food"] = 0.0
	challenges.process_season("AUTUMN", 1, {})
	check(instance != null and instance.severity == 3, "four short households reach Major severity")
	feed_all_households(society)
	challenges.process_season("WINTER", 1, {})
	check(instance != null and instance.status == ChallengeInstance.STATUS_RESOLVED
		and instance.final_outcome == "automatic", "shortage resolves automatically when households are fed")
	check(challenges.instance_of(&"food_shortage") == null, "resolved shortage is no longer active")
	var history_size := challenges.event_history.size()
	challenges.process_season("WINTER", 1, {})
	check(challenges.event_history.size() == history_size, "re-processing the same season label changes nothing")
	check(not challenges.is_game_over(), "a resolved shortage causes no game over")
	free_world(world)
	await process_frame


func test_other_simulation_challenges() -> void:
	# Severe winter from weather
	var world := make_world(3)
	var weather: WeatherController = world["weather"]
	var challenges: ChallengeManager = world["challenges"]
	weather.set_weather(WeatherController.SNOWSTORM, "WINTER")
	challenges.process_season("WINTER", 1, {})
	var winter := challenges.instance_of(&"severe_winter")
	check(winter != null and winter.severity == 3 and winter.category == &"ENVIRONMENTAL",
		"a snowstorm raises a Major severe winter challenge")
	weather.set_weather(WeatherController.CLEAR, "WINTER")
	challenges.process_season("SPRING", 2, {})
	check(winter != null and winter.status == ChallengeInstance.STATUS_RESOLVED,
		"severe winter resolves automatically when the weather clears")
	free_world(world)

	# Tool shortage
	var tools_world := make_world(4)
	var tools_society: PopulationManager = tools_world["society"]
	var tools_challenges: ChallengeManager = tools_world["challenges"]
	tools_society.assign_job(1, &"woodcutter")
	tools_challenges.process_season("SPRING", 1, {})
	var tools := tools_challenges.instance_of(&"tool_shortage")
	check(tools != null and tools.category == &"PRODUCTION_INFRASTRUCTURE" and tools.severity == 1,
		"a worker without a tool raises a tool shortage")
	var axe := tools_society.grant_item(1, &"tool_axe")
	tools_society.assign_tool(1, axe)
	tools_challenges.process_season("SUMMER", 1, {})
	check(tools != null and tools.status == ChallengeInstance.STATUS_RESOLVED,
		"tool shortage resolves when the worker gets a tool")
	free_world(tools_world)

	# Low satisfaction
	var mood_world := make_world(5)
	var mood_society: PopulationManager = mood_world["society"]
	var mood_challenges: ChallengeManager = mood_world["challenges"]
	for household in mood_society.households.values():
		household.satisfaction = 30.0
	mood_challenges.process_season("SPRING", 1, {})
	var mood := mood_challenges.instance_of(&"low_satisfaction")
	check(mood != null and mood.category == &"SOCIAL" and mood.severity == 3,
		"unhappy households raise a low satisfaction challenge with severity from scope")
	for household in mood_society.households.values():
		household.satisfaction = 70.0
	mood_challenges.process_season("SUMMER", 1, {})
	check(mood != null and mood.status == ChallengeInstance.STATUS_RESOLVED,
		"low satisfaction resolves when households recover")
	free_world(mood_world)

	# Predator threat from animals
	var wild_world := make_world(6)
	var animals: AnimalManager = wild_world["animals"]
	var wild_challenges: ChallengeManager = wild_world["challenges"]
	animals.threats.append({"species_id": &"wolf", "kind": "predator", "severity": "moderate",
		"season": "1 SPRING", "adults": 2, "description": "Wolves prowl"})
	wild_challenges.process_season("SPRING", 1, {})
	var predator := wild_challenges.instance_of(&"predator_threat")
	check(predator != null and predator.category == &"ECOLOGICAL" and predator.severity == 2,
		"an animal threat raises a predator threat challenge")
	wild_challenges.process_season("SUMMER", 1, {})
	check(predator != null and predator.status == ChallengeInstance.STATUS_RESOLVED,
		"predator threat fades when no new threat is reported")
	free_world(wild_world)
	await process_frame


# ------------------------------------------------------------------ 3. random events, eligibility, cooldowns

func test_random_events_eligibility_and_cooldowns() -> void:
	var world := make_world(7)
	var challenges: ChallengeManager = world["challenges"]
	var last_start: Dictionary = {}
	var cooldown_ok := true
	var concurrent_ok := true
	var harvest_seasons_ok := true
	var random_count := 0
	for step in 60:
		var year := 1 + step / 4
		var season_name: String = SEASONS[step % 4]
		var before_events := started_events(challenges).size()
		challenges.process_season(season_name, year, {})
		var started := started_events(challenges)
		for index in range(before_events, started.size()):
			var entry: Dictionary = started[index]
			var def: ChallengeDefinition = challenges.definitions.get(StringName(str(entry["definition_id"])))
			if def == null or def.event_kind != &"RANDOM":
				continue
			random_count += 1
			var label := "%d %s" % [year, season_name]
			var current := season_index_of(label)
			var def_key := String(def.challenge_id)
			if last_start.has(def_key):
				if current - int(last_start[def_key]) < def.cooldown_seasons:
					cooldown_ok = false
			last_start[def_key] = current
			if def.challenge_id == &"bountiful_harvest" and not (season_name == "SUMMER" or season_name == "AUTUMN"):
				harvest_seasons_ok = false
		var counts: Dictionary = {}
		for instance in challenges.active_instances():
			var key := String(instance.definition_id)
			counts[key] = int(counts.get(key, 0)) + 1
			if int(counts[key]) > 1:
				concurrent_ok = false
	check(random_count >= 2, "random events fire over time in a healthy village (%d)" % random_count)
	check(cooldown_ok, "random events respect their cooldown between occurrences")
	check(concurrent_ok, "a definition never has two concurrent active instances")
	check(harvest_seasons_ok, "bountiful harvest fires only in summer or autumn")
	# Eligibility by population: a tiny village never sees bandits or caravans
	var tiny := make_world(8)
	var tiny_society: PopulationManager = tiny["society"]
	for person_id in [5, 6, 7, 8]:
		tiny_society.persons[person_id].alive = false
	var tiny_challenges: ChallengeManager = tiny["challenges"]
	for step in 60:
		tiny_challenges.process_season(SEASONS[step % 4], 1 + step / 4, {})
	var ineligible_seen := false
	for entry in started_events(tiny_challenges):
		var def_id := String(str(entry["definition_id"]))
		if def_id == "bandit_raid" or def_id == "trader_caravan":
			ineligible_seen = true
	check(tiny_society.population() == 4 and not ineligible_seen,
		"bandit raid and trader caravan require a minimum population")
	free_world(tiny)
	# Weather gate: bountiful harvest needs clear or cloudy weather
	var storm_world := make_world(9)
	var storm_weather: WeatherController = storm_world["weather"]
	var storm_challenges: ChallengeManager = storm_world["challenges"]
	for step in 40:
		var season_name: String = SEASONS[step % 4]
		storm_weather.set_weather(WeatherController.SNOWSTORM, season_name)
		storm_challenges.process_season(season_name, 1 + step / 4, {})
	var harvest_in_storm := false
	for entry in started_events(storm_challenges):
		if str(entry["definition_id"]) == "bountiful_harvest":
			harvest_in_storm = true
	check(not harvest_in_storm, "bountiful harvest does not fire in a snowstorm")
	free_world(storm_world)
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 4. player responses and economy

func test_responses_and_economy() -> void:
	var world := make_world(10)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	short_all_households(society)
	challenges.process_season("SPRING", 1, {})
	var shortage := challenges.instance_of(&"food_shortage")
	check(shortage != null and shortage.severity == 3, "food shortage reaches Major severity with all households short")
	var treasury_before := society.treasury.balance("treasury")
	var result := challenges.respond(shortage.instance_id, &"import_food")
	check(bool(result["ok"]) and not bool(result["resolved"]), "importing food applies without resolving a Major shortage")
	var expected_cost := 3000 + int(round(8.0 * float(Market.PRICES["food"]))) * society.households.size()
	check(society.treasury.balance("treasury") == treasury_before - expected_cost,
		"response cost and the external food purchase are paid from the treasury")
	for household in society.households.values():
		if absf(float(household.stock.get("food", 0.0)) - 8.0) > 0.001:
			result = {"ok": false}
	check(bool(result["ok"]), "imported food reaches every household")
	check(shortage.severity == 1, "importing food lowers severity by two steps")
	var ledger_ok := false
	var purchase_ok := false
	for entry in society.treasury.ledger:
		if str(entry["reason"]) == "challenge_response" and str(entry["to"]) == "trader":
			ledger_ok = true
		if str(entry["reason"]) == "challenge_food_purchase" and str(entry["from"]) == "treasury":
			purchase_ok = true
	check(ledger_ok and purchase_ok, "response cost and food relief are recorded in the ledger")
	var again := challenges.respond(shortage.instance_id, &"import_food")
	check(not bool(again["ok"]) and str(again["reason"]) == "already_responded",
		"the same response cannot be applied twice")
	var ration := challenges.respond(shortage.instance_id, &"ration")
	check(bool(ration["ok"]) and bool(ration["resolved"]), "rationing lowers severity to zero and resolves")
	check(shortage.status == ChallengeInstance.STATUS_RESOLVED and shortage.final_outcome == "response:ration",
		"resolved challenge records the chosen response as outcome")
	check(not bool(challenges.respond(shortage.instance_id, &"ration")["ok"]), "resolved challenge takes no more responses")
	# Insufficient funds and unknown responses
	var poor := make_world(11)
	var poor_society: PopulationManager = poor["society"]
	var poor_challenges: ChallengeManager = poor["challenges"]
	poor_society.households[1].stock["food"] = 0.0
	poor_challenges.process_season("SPRING", 1, {})
	var poor_shortage := poor_challenges.instance_of(&"food_shortage")
	drain_treasury(poor_society)
	var ledger_size := poor_society.treasury.ledger.size()
	var refused := poor_challenges.respond(poor_shortage.instance_id, &"import_food")
	check(not bool(refused["ok"]) and str(refused["reason"]) == "insufficient_funds",
		"response is refused when the treasury cannot pay")
	check(poor_shortage.severity == 1 and poor_shortage.applied_responses.is_empty()
		and poor_society.treasury.ledger.size() == ledger_size, "refused response changes nothing")
	var unknown := poor_challenges.respond(poor_shortage.instance_id, &"do_magic")
	check(not bool(unknown["ok"]) and str(unknown["reason"]) == "unknown_response", "unknown response is rejected")
	free_world(poor)
	# Random-event responses: bandit raid and trader caravan
	var raid_def: ChallengeDefinition = challenges.definitions[&"bandit_raid"]
	var raid := challenges._spawn_instance(raid_def, 2, 1, "test", -1, 0, 99)
	var ignore := challenges.respond(raid.instance_id, &"ignore")
	check(bool(ignore["ok"]) and raid.severity == 3 and not bool(ignore["resolved"]),
		"ignoring a raid raises its severity")
	var treasury_raid := society.treasury.balance("treasury")
	var pay := challenges.respond(raid.instance_id, &"pay_guard_bonus")
	check(bool(pay["ok"]) and bool(pay["resolved"]) and society.treasury.balance("treasury") == treasury_raid - 2000,
		"paying the guard bounty resolves the raid through the treasury")
	var caravan_def: ChallengeDefinition = challenges.definitions[&"trader_caravan"]
	var caravan := challenges._spawn_instance(caravan_def, 1, 1, "test", -1, 0, 99)
	var household: HouseholdData = society.households[1]
	var food_before := float(household.stock.get("food", 0.0))
	var wood_before := float(household.stock.get("wood", 0.0))
	var trade := challenges.respond(caravan.instance_id, &"trade")
	check(bool(trade["ok"]) and bool(trade["resolved"]), "trading with the caravan resolves the opportunity")
	check(absf(float(household.stock.get("food", 0.0)) - (food_before + 3.0)) < 0.001
		and absf(float(household.stock.get("wood", 0.0)) - (wood_before + 2.0)) < 0.001,
		"caravan trade delivers food and wood to the households")
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 5. dependency chains and cycle guards

func test_chains_and_cycle_guards() -> void:
	var world := make_world(12)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	short_all_households(society)
	challenges.process_season("SPRING", 1, {})
	var shortage := challenges.instance_of(&"food_shortage")
	var pressure := challenges.instance_of(&"economic_pressure")
	check(shortage != null and pressure != null, "a Major food shortage spawns economic pressure")
	check(pressure != null and pressure.parent_instance_id == shortage.instance_id and pressure.depth == 1,
		"chain child records its parent and depth")
	challenges.process_season("SUMMER", 1, {})
	var unrest := challenges.instance_of(&"social_unrest")
	check(unrest != null and unrest.depth == 2, "economic pressure chains into social unrest at depth 2")
	challenges.process_season("AUTUMN", 1, {})
	challenges.process_season("WINTER", 1, {})
	var pressure_children := 0
	for instance in challenges.instances.values():
		if instance.definition_id == &"economic_pressure" and instance.parent_instance_id == shortage.instance_id:
			pressure_children += 1
	check(pressure_children == 1, "a parent spawns its chain child only once")
	var depths_ok := true
	for instance in challenges.instances.values():
		if instance.depth > challenges.max_chain_depth:
			depths_ok = false
	check(depths_ok, "chain depth stays within the configured maximum")
	# Cycle guard: a child pointing back at an ancestor is never spawned
	var econ_def: ChallengeDefinition = challenges.definitions[&"economic_pressure"]
	var original_child := econ_def.chain_child_id
	econ_def.chain_child_id = &"food_shortage"
	check(challenges._has_ancestor(pressure, &"food_shortage") and challenges._has_ancestor(pressure, &"economic_pressure"),
		"ancestor lookup finds the parent chain")
	challenges.process_season("SPRING", 2, {})
	var shortage_count := 0
	for instance in challenges.instances.values():
		if instance.definition_id == &"food_shortage":
			shortage_count += 1
	check(shortage_count == 1, "dependency cycles are detected and blocked")
	econ_def.chain_child_id = original_child
	free_world(world)
	# Maximum chain depth stops further children
	var shallow := make_world(13)
	var shallow_society: PopulationManager = shallow["society"]
	var shallow_challenges: ChallengeManager = shallow["challenges"]
	shallow_challenges.max_chain_depth = 1
	short_all_households(shallow_society)
	shallow_challenges.process_season("SPRING", 1, {})
	shallow_challenges.process_season("SUMMER", 1, {})
	check(shallow_challenges.instance_of(&"economic_pressure") != null, "depth 1 child is allowed")
	check(shallow_challenges.instance_of(&"social_unrest") == null, "depth 2 child is blocked by max_chain_depth")
	free_world(shallow)
	await process_frame


# ------------------------------------------------------------------ 6. configurable failure

func test_failure_configuration() -> void:
	# Survival: empty village ends the run immediately, once
	var empty := make_world(14)
	var empty_society: PopulationManager = empty["society"]
	var empty_challenges: ChallengeManager = empty["challenges"]
	var emissions := [0]
	empty_challenges.game_over.connect(func(_category: StringName) -> void: emissions[0] += 1)
	for person in empty_society.persons.values():
		person.alive = false
	empty_challenges.process_season("SPRING", 1, {})
	check(empty_challenges.is_game_over() and empty_challenges.game_over_category == &"SURVIVAL",
		"an empty village triggers survival failure")
	check(emissions[0] == 1, "game over signal fires once")
	empty_challenges.process_season("SUMMER", 1, {})
	check(emissions[0] == 1, "game over is not emitted again on later seasons")
	free_world(empty)
	# Grace period: a critical shortage must persist before failure
	var grace := make_world(15)
	var grace_society: PopulationManager = grace["society"]
	var grace_challenges: ChallengeManager = grace["challenges"]
	short_all_households(grace_society)
	grace_challenges.process_season("SPRING", 1, {})
	check(not grace_challenges.is_game_over(), "first critical shortage season is within the grace period")
	grace_challenges.process_season("SUMMER", 1, {})
	check(grace_challenges.is_game_over() and grace_challenges.game_over_category == &"SURVIVAL",
		"persistent critical shortage ends the run after the grace period")
	free_world(grace)
	# Recovery resets the failure pressure
	var recover := make_world(16)
	var recover_society: PopulationManager = recover["society"]
	var recover_challenges: ChallengeManager = recover["challenges"]
	short_all_households(recover_society)
	recover_challenges.process_season("SPRING", 1, {})
	feed_all_households(recover_society)
	recover_challenges.process_season("SUMMER", 1, {})
	check(int(recover_challenges.failure_pressure["SURVIVAL"]) == 0 and not recover_challenges.is_game_over(),
		"recovery clears the failure pressure")
	short_all_households(recover_society)
	recover_challenges.process_season("AUTUMN", 1, {})
	check(not recover_challenges.is_game_over(), "pressure restarts after a recovery")
	free_world(recover)
	# No game over mode keeps the world running
	var sandbox := make_world(17)
	var sandbox_society: PopulationManager = sandbox["society"]
	var sandbox_challenges: ChallengeManager = sandbox["challenges"]
	sandbox_challenges.set_no_game_over(true)
	short_all_households(sandbox_society)
	for step in 4:
		sandbox_challenges.process_season(SEASONS[step], 1, {})
	check(not sandbox_challenges.is_game_over(), "no-game-over mode lets the player continue after a crisis")
	sandbox_challenges.set_no_game_over(false)
	sandbox_challenges.process_season("SPRING", 2, {})
	check(sandbox_challenges.is_game_over(), "turning no-game-over off allows failure again")
	free_world(sandbox)
	# Social failure configured independently
	var social := make_world(18)
	var social_society: PopulationManager = social["society"]
	var social_challenges: ChallengeManager = social["challenges"]
	for person_id in [5, 6, 7, 8]:
		social_society.persons[person_id].alive = false
	social_challenges.process_season("SPRING", 1, {})
	check(not social_challenges.is_game_over(), "social failure is disabled by default")
	social_challenges.set_failure(&"SOCIAL", true, 1, 5)
	social_challenges.process_season("SUMMER", 1, {})
	check(social_challenges.is_game_over() and social_challenges.game_over_category == &"SOCIAL",
		"enabled social failure triggers when population falls below the threshold")
	free_world(social)
	# Economic failure with grace period
	var economic := make_world(19)
	var economic_society: PopulationManager = economic["society"]
	var economic_challenges: ChallengeManager = economic["challenges"]
	economic_challenges.set_failure(&"ECONOMIC", true, 2, 50000)
	drain_treasury(economic_society)
	economic_challenges.process_season("SPRING", 1, {})
	check(not economic_challenges.is_game_over(), "economic failure waits for its grace period")
	economic_challenges.process_season("SUMMER", 1, {})
	check(economic_challenges.is_game_over() and economic_challenges.game_over_category == &"ECONOMIC",
		"sustained empty treasury triggers economic failure")
	free_world(economic)
	# Military failure from a critical raid
	var military := make_world(20)
	var military_challenges: ChallengeManager = military["challenges"]
	military_challenges.set_failure(&"MILITARY", true, 1, 4)
	var raid_def: ChallengeDefinition = military_challenges.definitions[&"bandit_raid"]
	military_challenges._spawn_instance(raid_def, 4, 0, "test", -1, 0, 99)
	military_challenges.process_season("SPRING", 1, {})
	check(military_challenges.is_game_over() and military_challenges.game_over_category == &"MILITARY",
		"a critical military challenge triggers military failure when enabled")
	free_world(military)
	await process_frame


# ------------------------------------------------------------------ 7. difficulty and save/load

func test_difficulty_and_save_load() -> void:
	# Difficulty: zero random event frequency suppresses random events
	var quiet := make_world(21)
	var quiet_challenges: ChallengeManager = quiet["challenges"]
	quiet_challenges.difficulty.random_event_frequency = 0.0
	for step in 30:
		quiet_challenges.process_season(SEASONS[step % 4], 1 + step / 4, {})
	check(quiet_challenges.instances.is_empty(), "zero random event frequency suppresses random events")
	free_world(quiet)
	# Deterministic replay with the same seed
	var first := make_world(22)
	var second := make_world(22)
	for step in 16:
		var season_name: String = SEASONS[step % 4]
		var year := 1 + step / 4
		first["challenges"].process_season(season_name, year, {})
		second["challenges"].process_season(season_name, year, {})
	check(first["challenges"].event_history.size() == second["challenges"].event_history.size(),
		"same seed gives the same event history length")
	var same_events := true
	for index in first["challenges"].event_history.size():
		if str(first["challenges"].event_history[index]["definition_id"]) \
				!= str(second["challenges"].event_history[index]["definition_id"]):
			same_events = false
	check(same_events, "same seed gives the same sequence of events")
	free_world(first)
	free_world(second)
	# Save/load round trip with active challenge, chain child, random event and failure pressure
	var world := make_world(23)
	var society: PopulationManager = world["society"]
	var challenges: ChallengeManager = world["challenges"]
	challenges.set_failure(&"SURVIVAL", true, 3, 0)
	short_all_households(society)
	challenges.process_season("SPRING", 1, {})
	var raid_def: ChallengeDefinition = challenges.definitions[&"bandit_raid"]
	var raid := challenges._spawn_instance(raid_def, 2, 0, "test", -1, 0, 99)
	challenges.process_season("SUMMER", 1, {})
	var shortage := challenges.instance_of(&"food_shortage")
	check(shortage != null and int(challenges.failure_pressure["SURVIVAL"]) >= 1, "state prepared with active challenges and pressure")
	var raw: Variant = JSON.parse_string(JSON.stringify(challenges.to_dict()))
	var copy_world := make_world(99)
	var copy_challenges: ChallengeManager = copy_world["challenges"]
	copy_challenges.from_dict(raw)
	check(copy_challenges.instances.size() == challenges.instances.size(), "all challenge instances survive save/load")
	var copy_shortage := copy_challenges.instance_of(&"food_shortage")
	check(copy_shortage != null and copy_shortage.instance_id == shortage.instance_id
		and copy_shortage.severity == shortage.severity and copy_shortage.status == shortage.status,
		"active shortage keeps id, severity and status after load")
	var copy_pressure := copy_challenges.instance_of(&"economic_pressure")
	check(copy_pressure != null and copy_pressure.parent_instance_id == shortage.instance_id
		and copy_pressure.depth == 1, "chain child keeps parent and depth after load")
	var copy_raid := copy_challenges.instance_of(&"bandit_raid")
	check(copy_raid != null and copy_raid.instance_id == raid.instance_id, "random event instance survives load")
	check(copy_challenges.event_history.size() == challenges.event_history.size(), "event history survives load")
	check(copy_challenges.cooldowns == challenges.cooldowns, "event cooldowns survive load")
	check(copy_challenges.failure_config == challenges.failure_config
		and copy_challenges.failure_pressure == challenges.failure_pressure,
		"failure configuration and pressure survive load")
	check(copy_challenges.last_processed_season == challenges.last_processed_season
		and copy_challenges.season_index == challenges.season_index, "processed season marker survives load")
	# Re-processing the saved season label duplicates nothing
	var history_size := copy_challenges.event_history.size()
	var instance_count := copy_challenges.instances.size()
	copy_challenges.process_season("SUMMER", 1, {})
	check(copy_challenges.event_history.size() == history_size and copy_challenges.instances.size() == instance_count,
		"loading does not recreate already processed events")
	# Responses still work once after load
	var copy_society: PopulationManager = copy_world["society"]
	var treasury_before: int = copy_society.treasury.balance("treasury")
	var response := copy_challenges.respond(copy_shortage.instance_id, &"import_food")
	var copy_expected := 3000 + int(round(8.0 * float(Market.PRICES["food"]))) * copy_society.households.size()
	check(bool(response["ok"]) and copy_society.treasury.balance("treasury") == treasury_before - copy_expected,
		"responses work on loaded challenges")
	check(str(copy_challenges.respond(copy_shortage.instance_id, &"import_food")["reason"]) == "already_responded",
		"loaded challenge still refuses a repeated response")
	free_world(copy_world)
	free_world(world)
	await process_frame


func _init() -> void:
	await test_definitions_and_clean_season()
	await test_food_shortage_severity_and_auto_resolve()
	await test_other_simulation_challenges()
	await test_random_events_eligibility_and_cooldowns()
	await test_responses_and_economy()
	await test_chains_and_cycle_guards()
	await test_failure_configuration()
	await test_difficulty_and_save_load()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
