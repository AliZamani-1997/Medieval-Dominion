extends SceneTree
## S2 foundations gate checks: simulation clock (pause, speed, season end), stable IDs and
## seeded RNG, ledger conservation (internal trade creates no money, no account goes
## negative without credit, coins change only through the trader), the central EventBus,
## save migration and save -> load -> save producing identical data.
## Run: godot --headless --path . --script res://tests/test_foundations.gd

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
	military.setup(society, seed_value, true)
	var weather := WeatherController.new()
	weather.setup(seed_value)
	var animals := AnimalManager.new()
	animals.setup(society, seed_value, true)
	var challenges := ChallengeManager.new()
	challenges.setup(society, military, weather, animals, seed_value)
	return {
		"society": society, "military": military, "weather": weather,
		"animals": animals, "challenges": challenges,
	}


func free_world(world: Dictionary) -> void:
	for key in ["challenges", "animals", "weather", "military", "society"]:
		var node: Node = world[key]
		node.free()


func assign_table_jobs(society: PopulationManager) -> void:
	var plan: Array[StringName] = [
		&"woodcutter", &"farmer", &"quarryman", &"farmer",
		&"builder", &"farmer", &"guard", &"farmer",
	]
	for index in plan.size():
		society.assign_job(index + 1, plan[index])


func advance_season(world: Dictionary, step: int) -> Dictionary:
	## Mirrors main.gd::_on_season_changed: society, animals, weather, challenges.
	var season: String = SEASONS[step % 4]
	var year := 1 + step / 4
	var society: PopulationManager = world["society"]
	var animals: AnimalManager = world["animals"]
	var weather: WeatherController = world["weather"]
	var challenges: ChallengeManager = world["challenges"]
	var summary := society.process_season(season, year)
	animals.process_season(season, year, summary)
	weather.roll_for_season(season, year)
	challenges.process_season(season, year, summary)
	return summary


func build_state(world: Dictionary, clock: TimeController) -> Dictionary:
	## Same shape as main.gd::_save().
	return {
		"season_index": clock.season_index,
		"season_elapsed": clock.season_elapsed,
		"society": world["society"].to_dict(),
		"military": world["military"].to_dict(),
		"weather": world["weather"].to_dict(),
		"animals": world["animals"].to_dict(),
		"challenges": world["challenges"].to_dict(),
	}


# ------------------------------------------------------------------ 1. simulation clock

func test_clock() -> void:
	var clock := TimeController.new()
	var events: Array = []
	var scales: Array = []
	var pauses: Array = []
	clock.season_changed.connect(func(index: int, year: int) -> void: events.append([index, year]))
	clock.time_scale_changed.connect(func(scale: float) -> void: scales.append(scale))
	clock.pause_changed.connect(func(paused: bool) -> void: pauses.append(paused))
	check(TimeController.SEASON_LENGTH_SECONDS == 180.0, "one season lasts 180 s at 1x")
	clock._process(90.0)
	check(is_equal_approx(clock.season_elapsed, 90.0) and events.is_empty(), "half a season passes without a season end")
	clock.set_paused(true)
	clock._process(500.0)
	check(is_equal_approx(clock.season_elapsed, 90.0) and pauses == [true], "pause stops the clock and emits pause_changed")
	clock.set_paused(false)
	clock.set_speed_index(1)
	check(is_equal_approx(clock.time_scale, 2.0) and scales == [2.0], "speed step 1 is 2x and emits time_scale_changed")
	clock._process(45.0)
	check(clock.season_index == 1 and events.size() == 1 and events[0] == [1, 1],
		"2x speed turns 45 s into 90 s and ends the season once")
	check(clock.season_name() == "SUMMER" and clock.year() == 1, "season index 1 is Summer of year 1")
	clock.skip_season()
	check(clock.season_index == 2 and events.size() == 2 and clock.season_name() == "AUTUMN", "skip_season ends the current season immediately")
	clock.set_speed_index(2)
	check(is_equal_approx(clock.time_scale, 4.0), "speed step 2 is 4x")
	clock.set_speed_index(9)
	check(is_equal_approx(clock.time_scale, 4.0) and clock.speed_index() == 2, "speed index clamps to the last step")
	for step in 4:
		clock.skip_season()
	check(clock.year() == 2 and clock.season_name() == "AUTUMN", "four season ends advance the year")
	clock.free()


# ------------------------------------------------------------------ 2. stable IDs and seeded RNG

func test_ids_and_rng() -> void:
	var a := make_world(42)
	var b := make_world(42)
	var c := make_world(43)
	assign_table_jobs(a["society"])
	assign_table_jobs(b["society"])
	assign_table_jobs(c["society"])
	for step in 4:
		advance_season(a, step)
		advance_season(b, step)
		advance_season(c, step)
	var json_a := JSON.stringify(a["society"].to_dict())
	var json_b := JSON.stringify(b["society"].to_dict())
	var json_c := JSON.stringify(c["society"].to_dict())
	check(json_a == json_b, "same seed and same inputs give identical society data after 4 seasons")
	check(json_a != json_c, "a different seed gives different society data")
	var society: PopulationManager = a["society"]
	var max_person_id := 0
	var unique_ids := true
	var seen := {}
	for person in society.persons.values():
		max_person_id = maxi(max_person_id, person.id)
		if seen.has(person.id):
			unique_ids = false
		seen[person.id] = true
	check(unique_ids, "every person id is unique")
	check(society.next_person_id > max_person_id, "next_person_id stays above every issued id (%d > %d)" % [society.next_person_id, max_person_id])
	check(society.next_household_id > 0 and society.next_family_id > 0, "household and family counters are live")
	# Save/load keeps the counters, so ids are never reused after loading.
	var copy := PopulationManager.new()
	copy.setup(999, true)
	copy.from_dict(JSON.parse_string(json_a))
	check(copy.next_person_id == society.next_person_id and copy.next_household_id == society.next_household_id,
		"load restores the id counters")
	var known_ids := {}
	for person in copy.persons.values():
		known_ids[person.id] = true
	copy.assign_job(1, &"farmer")
	copy.process_season("SPRING", 2)
	var no_reuse := true
	for person in copy.persons.values():
		if person.id >= society.next_person_id and known_ids.has(person.id):
			no_reuse = false
	check(no_reuse, "new people created after load get fresh ids")
	copy.free()
	free_world(a)
	free_world(b)
	free_world(c)


# ------------------------------------------------------------------ 3. ledger conservation

func test_ledger_conservation() -> void:
	var world := make_world(5)
	var society: PopulationManager = world["society"]
	var treasury: Treasury = society.treasury
	check(treasury.balance("treasury") == PopulationManager.START_TREASURY and treasury.balance("trader") == 0,
		"new village starts with 1000 coins in the treasury and an empty trader account")
	var total_before := treasury.total_village_coins()
	var ledger_before := treasury.ledger.size()
	check(treasury.transfer("treasury", "house_1", 5000, "test_grant"), "internal transfer is accepted")
	check(treasury.total_village_coins() == total_before, "internal transfer creates no money")
	check(treasury.ledger.size() == ledger_before + 1 and treasury.ledger[-1]["reason"] == "test_grant"
		and int(treasury.ledger[-1]["amount"]) == 5000, "every transfer is logged with its reason and positive amount")
	var house_balance := treasury.balance("house_1")
	check(not treasury.transfer("house_1", "house_2", house_balance + 1, "test_overdraft"), "a household cannot overspend")
	check(treasury.balance("house_1") == house_balance and treasury.balance("house_2") == 0,
		"a refused transfer leaves balances unchanged")
	check(not treasury.transfer("treasury", "house_1", treasury.balance("treasury") + 1, "test_overdraft"),
		"the treasury cannot go negative")
	check(treasury.transfer("trader", "house_1", 1000, "trader_buy"), "coins enter only through the trader")
	check(treasury.total_village_coins() == total_before + 1000 and treasury.balance("trader") == -1000,
		"trader payment raises village coins by exactly the paid amount")
	# Season loop: internal trade only moves coins; village + trader stays constant.
	assign_table_jobs(society)
	var combined := treasury.total_village_coins() + treasury.balance("trader")
	var conserved := true
	var no_negative := true
	for step in 8:
		advance_season(world, step)
		if treasury.total_village_coins() + treasury.balance("trader") != combined:
			conserved = false
		for account_id in treasury.accounts:
			if account_id != "trader" and treasury.balance(account_id) < 0:
				no_negative = false
	check(conserved, "village coins + trader account stay constant across 8 seasons (no money created)")
	check(no_negative, "no village account is negative without credit")
	check(treasury.balance("trader") <= 0, "the trader pays out new coins (negative external balance)")
	free_world(world)


# ------------------------------------------------------------------ 4. central event bus

func test_event_bus() -> void:
	EventBus.reset()
	var bus := EventBus.shared()
	check(bus == EventBus.shared(), "EventBus.shared() returns the same instance")
	var transfers: Array = []
	var seasons: Array = []
	var challenges_started: Array = []
	var challenges_resolved: Array = []
	bus.money_transferred.connect(func(from_id: String, to_id: String, amount: int, reason: String) -> void:
		transfers.append([from_id, to_id, amount, reason]))
	bus.season_processed.connect(func(season_name: String, year: int, _summary: Dictionary) -> void:
		seasons.append([season_name, year]))
	bus.challenge_started.connect(func(definition_id: StringName, instance_id: int) -> void:
		challenges_started.append([definition_id, instance_id]))
	bus.challenge_resolved.connect(func(definition_id: StringName, instance_id: int, outcome: String) -> void:
		challenges_resolved.append([definition_id, instance_id, outcome]))
	var world := make_world(9)
	var society: PopulationManager = world["society"]
	check(society.open_service(&"healer")["ok"], "opening a service succeeds in the fresh village")
	check(transfers.size() == 1 and transfers[0][0] == "treasury" and transfers[0][1] == "trader"
		and transfers[0][2] == PopulationManager.SERVICE_COSTS[&"healer"] and transfers[0][3] == "service_healer",
		"money_transferred fires for the service payment")
	assign_table_jobs(society)
	advance_season(world, 0)
	check(seasons.size() == 1 and seasons[0][0] == "SPRING" and int(seasons[0][1]) == 1,
		"season_processed fires once per season")
	check(transfers.size() > 1, "season settlement emits money_transferred for its ledger entries")
	# Force a challenge: no food left in every household, then end the next season.
	for household in society.households.values():
		household.stock["food"] = 0.0
	advance_season(world, 1)
	check(not challenges_started.is_empty() and not challenges_resolved.is_empty(),
		"challenge_started and challenge_resolved fire from the challenge manager")
	free_world(world)
	EventBus.reset()
	check(EventBus.shared() != bus, "EventBus.reset() drops every listener")


# ------------------------------------------------------------------ 5. save versioning and migration

func test_save_migration() -> void:
	var payload := {"version": SaveManager.SAVE_VERSION, "saved_at": "now", "state": {"season_index": 3}}
	var migrated := SaveManager.migrate(payload)
	check(not migrated.is_empty() and migrated["state"]["season_index"] == 3, "current save version passes migration unchanged")
	check(SaveManager.migrate({"version": SaveManager.SAVE_VERSION + 1, "state": {}}).is_empty(),
		"a newer save version is rejected")
	check(SaveManager.migrate({"version": 0, "state": {}}).is_empty(), "version 0 is rejected")
	check(SaveManager.migrate({"state": {}}).is_empty(), "a save without a version is rejected")
	check(SaveManager.migrate({"version": 1, "state": "broken"}).get("state", {}) == "broken",
		"migration keeps the payload for the state shape check in load_game")
	check(SaveManager.SAVE_VERSION == 2 and SaveManager.MIGRATIONS.has(1),
		"schema is at version 2 with the v1 -> v2 migration registered")
	var migrated_v1 := SaveManager.migrate({"version": 1, "saved_at": "old", "state": {"season_index": 5}})
	check(int(migrated_v1.get("version", 0)) == 2 and int(migrated_v1["state"].get("season_index", -1)) == 5
		and migrated_v1["state"].has("tutorial") and bool(migrated_v1["state"]["tutorial"].get("finished", false)),
		"a v1 save migrates to v2 with the tutorial marked finished and its state kept")


# ------------------------------------------------------------------ 6. save -> load -> save identical

func test_save_load_save_identical() -> void:
	var world := make_world(21)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	assign_table_jobs(society)
	society.open_service(&"school")
	military.recruit_professional(1)
	var clock := TimeController.new()
	clock.season_index = 1
	clock.season_elapsed = 73.5
	for step in 5:
		advance_season(world, step)
	var first_state := build_state(world, clock)
	# Save: the same payload shape SaveManager.save_game writes.
	var saved_payload := {"version": SaveManager.SAVE_VERSION, "saved_at": "2026-12-29T00:00:00", "state": first_state}
	var parsed: Variant = JSON.parse_string(JSON.stringify(saved_payload, "\t"))
	check(typeof(parsed) == TYPE_DICTIONARY, "save payload serializes to JSON")
	var migrated := SaveManager.migrate(parsed as Dictionary)
	check(not migrated.is_empty(), "saved payload passes migrate()")
	var loaded_state: Dictionary = migrated["state"]
	# Load into a fresh world the same way main.gd::_load does.
	var copy := make_world(999)
	copy["society"].from_dict(loaded_state["society"])
	copy["military"].from_dict(loaded_state["military"])
	copy["weather"].from_dict(loaded_state["weather"])
	copy["animals"].from_dict(loaded_state["animals"])
	copy["challenges"].from_dict(loaded_state["challenges"])
	var copy_clock := TimeController.new()
	copy_clock.season_index = int(loaded_state["season_index"])
	copy_clock.season_elapsed = float(loaded_state["season_elapsed"])
	# Save again from the loaded state.
	var second_state := build_state(copy, copy_clock)
	if not _deep_equal(first_state, second_state):
		_report_first_difference(first_state, second_state)
	check(_deep_equal(first_state, second_state),
		"save -> load -> save gives identical data (key order ignored, JSON numbers compared by value)")
	# A second save/load cycle is even byte-identical: JSON has one number type, so the
	# first round-trip is the only place where free-form history ints become floats.
	var copy2 := make_world(998)
	copy2["society"].from_dict(JSON.parse_string(JSON.stringify(second_state["society"])))
	copy2["military"].from_dict(JSON.parse_string(JSON.stringify(second_state["military"])))
	copy2["weather"].from_dict(JSON.parse_string(JSON.stringify(second_state["weather"])))
	copy2["animals"].from_dict(JSON.parse_string(JSON.stringify(second_state["animals"])))
	copy2["challenges"].from_dict(JSON.parse_string(JSON.stringify(second_state["challenges"])))
	var copy2_clock := TimeController.new()
	copy2_clock.season_index = int(second_state["season_index"])
	copy2_clock.season_elapsed = float(second_state["season_elapsed"])
	var third_state := build_state(copy2, copy2_clock)
	check(JSON.stringify(second_state) == JSON.stringify(third_state), "a second save/load cycle is byte-identical")
	# The loaded world keeps simulating identically.
	var summary_original := advance_season(world, 5)
	var summary_copy := advance_season(copy, 5)
	check(int(summary_original["treasury"]) == int(summary_copy["treasury"])
		and summary_original["household_coins"] == summary_copy["household_coins"]
		and society.population() == copy["society"].population(),
		"the next season after load matches the original")
	clock.free()
	copy_clock.free()
	copy2_clock.free()
	free_world(world)
	free_world(copy)
	free_world(copy2)


func _deep_equal(a: Variant, b: Variant) -> bool:
	## Structural equality: dictionary key order is ignored and int/float compare by value.
	var ta := typeof(a)
	var tb := typeof(b)
	if ta == TYPE_DICTIONARY and tb == TYPE_DICTIONARY:
		if (a as Dictionary).size() != (b as Dictionary).size():
			return false
		for key in a:
			if not (b as Dictionary).has(key) or not _deep_equal(a[key], b[key]):
				return false
		return true
	if ta == TYPE_ARRAY and tb == TYPE_ARRAY:
		if (a as Array).size() != (b as Array).size():
			return false
		for i in (a as Array).size():
			if not _deep_equal(a[i], b[i]):
				return false
		return true
	if (ta == TYPE_INT or ta == TYPE_FLOAT) and (tb == TYPE_INT or tb == TYPE_FLOAT):
		if ta == TYPE_INT and tb == TYPE_INT:
			return int(a) == int(b)
		# JSON text stores decimals as shortest digits, so floats compare with a tiny tolerance.
		return absf(float(a) - float(b)) <= 1e-9 * maxf(1.0, absf(float(a)))
	if (ta == TYPE_STRING or ta == TYPE_STRING_NAME) and (tb == TYPE_STRING or tb == TYPE_STRING_NAME):
		return str(a) == str(b)      # JSON turns StringName ids back into plain strings
	return ta == tb and a == b


func _report_first_difference(first: Variant, second: Variant, path: String = "") -> bool:
	if _deep_equal(first, second):
		return true
	if typeof(first) == TYPE_DICTIONARY and typeof(second) == TYPE_DICTIONARY:
		for key in first:
			if not (second as Dictionary).has(key):
				print("DIFF missing key ", path, "/", key)
				return false
			if not _report_first_difference(first[key], second[key], "%s/%s" % [path, str(key)]):
				return false
		for key in second:
			if not (first as Dictionary).has(key):
				print("DIFF extra key ", path, "/", key)
				return false
		return false
	if typeof(first) == TYPE_ARRAY and typeof(second) == TYPE_ARRAY:
		if (first as Array).size() != (second as Array).size():
			print("DIFF array size ", path, " ", (first as Array).size(), " vs ", (second as Array).size())
			return false
		for i in (first as Array).size():
			if not _report_first_difference(first[i], second[i], "%s[%d]" % [path, i]):
				return false
		return false
	print("DIFF ", path, " first=", first, " second=", second)
	return false


func _init() -> void:
	test_clock()
	test_ids_and_rng()
	test_ledger_conservation()
	test_event_bus()
	test_save_migration()
	test_save_load_save_identical()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
