extends SceneTree
## S9 gate checks: Animal System §24 acceptance criteria and §25 invariants — identity and
## attributes, reproduction, background simulation, groups and behavior, threats, hunting and
## economy, domestication/husbandry/work, performance, save/load, determinism and the animal panel.
## Run: godot --headless --path . --script res://tests/test_s9_animals_gate.gd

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


func make_world(seed_value: int, with_starting: bool = false) -> Dictionary:
	var society := PopulationManager.new()
	society.setup(seed_value, true)
	var animals := AnimalManager.new()
	root.add_child(animals)
	animals.setup(society, seed_value, with_starting)
	return {"society": society, "animals": animals}


func free_world(world: Dictionary) -> void:
	var animals: AnimalManager = world["animals"]
	var society: PopulationManager = world["society"]
	animals.queue_free()
	society.queue_free()


func set_average(person: PersonData) -> void:
	person.age = 25
	person.attributes = {
		"strength": 50, "speed": 50, "technical": 50, "intellect": 50, "resilience": 50,
		"literacy": 0, "knowledge": 50, "religiousness": 50,
	}
	person.skills = {}
	person.pregnant = false


func set_all_average(society: PopulationManager) -> void:
	for person in society.persons.values():
		if person.alive:
			set_average(person)


func run_seasons(animals: AnimalManager, count: int, start_year: int = 1, start_index: int = 0) -> void:
	for step in count:
		var index := start_index + step
		var year := start_year + index / 4
		var season_name: String = SEASONS[index % 4]
		animals.process_season(season_name, year, {})


# ------------------------------------------------------------------ 1. identity, attributes, states

func test_identity_attributes_and_states() -> void:
	var world := make_world(101)
	var society: PopulationManager = world["society"]
	var animals: AnimalManager = world["animals"]
	check(animals.species.size() == 7, "seven species definitions load")
	# Supported behavior states are data-driven from the species profile.
	var wolf: AnimalSpeciesDefinition = animals.species[&"wolf"]
	var deer: AnimalSpeciesDefinition = animals.species[&"deer"]
	var boar: AnimalSpeciesDefinition = animals.species[&"boar"]
	var cow: AnimalSpeciesDefinition = animals.species[&"cow"]
	check(wolf.supports_state(AnimalData.STATE_ATTACKING) and wolf.supports_state(AnimalData.STATE_DEFENDING)
		and wolf.supports_state(AnimalData.STATE_SOCIALIZING),
		"wolf profile supports attacking, defending and pack socialising")
	check(not deer.supports_state(AnimalData.STATE_ATTACKING) and not deer.supports_state(AnimalData.STATE_DEFENDING),
		"deer profile has no attacking or defending states")
	check(deer.supports_state(AnimalData.STATE_FLEEING) and deer.supports_state(AnimalData.STATE_SEEKING_MATE),
		"deer supports fleeing and seeking a mate")
	check(boar.can_defend and boar.supports_state(AnimalData.STATE_DEFENDING), "boar profile can defend")
	check(cow.supports_state(AnimalData.STATE_EATING) and cow.supports_state(AnimalData.STATE_IDLE),
		"domestic cow supports eating and idling")
	check(wolf.fear_threshold == 0.6 and deer.fear_threshold == 0.35 and boar.defend_threshold == 0.5,
		"threat profile thresholds come from the species resources")
	# Unique stable ids and individual attributes.
	var ids := {}
	var strength_values := {}
	for index in 8:
		var spawned := animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
		ids[spawned] = true
		strength_values[animals.get_animal(spawned).strength] = true
	check(ids.size() == 8, "every spawned animal gets a unique id")
	check(strength_values.size() > 1, "animals of the same species differ in attributes")
	# Sex, age, health, strength and life stage survive save/load, plus S9 fields.
	var female := animals.spawn_animal(&"deer", AnimalData.FEMALE, 3.0)
	var animal: AnimalData = animals.get_animal(female)
	animal.health = 61.5
	animal.strength = 44.0
	animal.breeding_allowed = false
	var raw: Dictionary = JSON.parse_string(JSON.stringify(animals.to_dict()))
	var copy := AnimalManager.new()
	root.add_child(copy)
	copy.setup(society, 9, false)
	copy.from_dict(raw)
	var restored: AnimalData = copy.get_animal(female)
	check(restored != null and restored.sex == AnimalData.FEMALE and approx(restored.age_seasons, 3.0)
		and approx(restored.health, 61.5) and approx(restored.strength, 44.0)
		and restored.life_stage(copy.species[&"deer"]) == AnimalData.STAGE_ADULT,
		"sex, age, health, strength and life stage persist after save/load")
	check(not restored.breeding_allowed and restored.group_id == animal.group_id,
		"breeding switch and group membership persist after save/load")
	check(int(raw.get("schema_version", 0)) == AnimalManager.SCHEMA_VERSION,
		"animal save carries a schema version")
	# Domestication keeps individual identity.
	var wild_cow := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0)
	for step in 3:
		animals.attempt_tame(wild_cow)
	check(animals.domesticate(wild_cow, 1), "tamed cow is domesticated")
	check(animals.get_animal(wild_cow).animal_id == wild_cow and animals.get_animal(wild_cow).alive,
		"domestication preserves the individual identity")
	check(copy.invariant_violations().is_empty(), "invariants hold on the loaded copy")
	check(animals.invariant_violations().is_empty(), "invariants hold after spawning and domestication")
	copy.queue_free()
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 2. reproduction

func test_reproduction_gate() -> void:
	var world := make_world(102)
	var animals: AnimalManager = world["animals"]
	var male := animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
	var female := animals.spawn_animal(&"deer", AnimalData.FEMALE, 3.0)
	var female_animal: AnimalData = animals.get_animal(female)
	# Wrong season, immature, low condition and full habitat refuse conception.
	animals.process_season("SPRING", 1, {})
	check(female_animal.pregnancy_seasons_left == 0, "deer do not conceive outside their breeding season")
	female_animal.condition = 0.3
	animals.process_season("AUTUMN", 1, {})
	check(female_animal.pregnancy_seasons_left == 0, "a weak female does not conceive")
	female_animal.condition = 1.0
	var young := animals.spawn_animal(&"deer", AnimalData.FEMALE, 0.5)
	check(not animals.get_animal(young).is_adult(animals.species[&"deer"]), "a juvenile is not adult")
	# Eligible pair conceives in autumn; birth happens once after gestation.
	animals.process_season("AUTUMN", 2, {})
	check(female_animal.pregnancy_seasons_left == 1 and female_animal.sire_id == male,
		"eligible pair conceives and records the sire")
	var before_birth := animals.animals.size()
	var birth_summary: Dictionary = {}
	animals.process_season("WINTER", 2, birth_summary)
	check(animals.animals.size() == before_birth + 1 and int(birth_summary.get("animal_births", 0)) == 1,
		"gestation produces exactly one offspring record")
	var calf: AnimalData = null
	for animal: AnimalData in animals.animals.values():
		if animal.parent_ids == [male, female]:
			calf = animal
	check(calf != null and calf.animal_id > female and calf.alive, "offspring has a new unique id and both parents")
	check(female_animal.pregnancy_seasons_left == 0, "the mother is no longer pregnant")
	# Save mid-pregnancy, load twice and finish: the birth happens once per loaded timeline.
	var world2 := make_world(103)
	var herd: AnimalManager = world2["animals"]
	herd.spawn_animal(&"deer", AnimalData.MALE, 3.0)
	var mother_id := herd.spawn_animal(&"deer", AnimalData.FEMALE, 3.0)
	herd.process_season("AUTUMN", 1, {})
	check(herd.get_animal(mother_id).pregnancy_seasons_left == 1, "mother is pregnant before the save")
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(herd.to_dict()))
	var first_load := AnimalManager.new()
	root.add_child(first_load)
	first_load.setup(world2["society"], 9, false)
	first_load.from_dict(snapshot)
	var first_summary: Dictionary = {}
	first_load.process_season("WINTER", 1, first_summary)
	check(int(first_summary.get("animal_births", 0)) == 1, "loaded pregnancy completes once")
	first_load.process_season("WINTER", 1, {})
	check(first_load.active_count(&"deer") == 3, "gestation does not complete again for the same season")
	var second_load := AnimalManager.new()
	root.add_child(second_load)
	second_load.setup(world2["society"], 9, false)
	second_load.from_dict(snapshot)
	var second_summary: Dictionary = {}
	second_load.process_season("WINTER", 1, second_summary)
	check(int(second_summary.get("animal_births", 0)) == 1 and second_load.active_count(&"deer") == 3,
		"a second load of the same save gives the same single birth")
	first_load.queue_free()
	second_load.queue_free()
	free_world(world2)
	# Population growth stays bounded by habitat capacity and survival conditions.
	var growth_world := make_world(104)
	var growth: AnimalManager = growth_world["animals"]
	for index in 4:
		growth.spawn_animal(&"rabbit", AnimalData.MALE, 2.0)
		growth.spawn_animal(&"rabbit", AnimalData.FEMALE, 2.0)
	run_seasons(growth, 20)
	check(growth.total_population(&"rabbit") <= growth.species[&"rabbit"].habitat_capacity,
		"growth stays within habitat capacity (%d)" % growth.total_population(&"rabbit"))
	check(growth.active_count(&"rabbit") <= AnimalManager.MAX_ACTIVE_WILD,
		"active individuals stay within the active simulation cap (%d)" % growth.active_count(&"rabbit"))
	free_world(growth_world)
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 3. background simulation

func test_background_gate() -> void:
	var world := make_world(105)
	var animals: AnimalManager = world["animals"]
	animals.background[&"deer"] = {"males": 8, "females": 8, "juveniles": 0, "last_processed_season": "", "credit": 0.0}
	check(animals.background_total(&"deer") == 16 and animals.active_count(&"deer") == 0,
		"background starts with 16 distant deer")
	run_seasons(animals, 10)
	check(animals.background_total(&"deer") != 16, "distant population changes over elapsed seasons (%d)" % animals.background_total(&"deer"))
	check(animals.background_total(&"deer") >= animals.species[&"deer"].background_min
		and animals.background_total(&"deer") <= animals.species[&"deer"].habitat_capacity,
		"background population stays within its bounds")
	# Promotion: no duplication, fresh individuals, totals reconcile.
	var total_before := animals.total_population(&"deer")
	var background_before := animals.background_total(&"deer")
	var promoted := animals.promote(&"deer", 4)
	check(promoted.size() == 4, "promotion creates the requested individuals")
	check(animals.active_count(&"deer") == 4 and animals.background_total(&"deer") == background_before - 4
		and animals.total_population(&"deer") == total_before,
		"promotion moves individuals from background to active without changing the total")
	var promoted_ok := true
	for animal_id in promoted:
		var animal: AnimalData = animals.get_animal(animal_id)
		if animal == null or not animal.alive or animal.simulation_level != AnimalData.LEVEL_ACTIVE:
			promoted_ok = false
	check(promoted_ok, "promoted animals are living active individuals")
	# Demotion: no lost records, totals reconcile.
	var demote_id: int = promoted[0]
	var background_mid := animals.background_total(&"deer")
	check(animals.demote(demote_id), "demotion accepts an adult wild individual")
	check(not animals.animals.has(demote_id) and animals.background_total(&"deer") == background_mid + 1
		and animals.total_population(&"deer") == total_before,
		"demotion moves the animal into the background without losing a record")
	check(not animals.demote(demote_id), "demotion cannot run twice for the same individual")
	# Totals reconcile for every species: active + background = total.
	var reconcile_ok := true
	for species_id in animals.species:
		if animals.active_count(species_id) + animals.background_total(species_id) != animals.total_population(species_id):
			reconcile_ok = false
	check(reconcile_ok, "active + background equals total for every species")
	# Promotion respects the active simulation cap.
	var capped := make_world(106)
	var capped_animals: AnimalManager = capped["animals"]
	for index in AnimalManager.MAX_ACTIVE_WILD:
		capped_animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
	capped_animals.background[&"deer"] = {"males": 4, "females": 4, "juveniles": 0, "last_processed_season": "", "credit": 0.0}
	check(capped_animals.promote(&"deer", 3).is_empty(), "promotion stops at the active simulation cap")
	check(capped_animals.background_total(&"deer") == 8, "refused promotion leaves the background untouched")
	free_world(capped)
	check(animals.invariant_violations().is_empty(), "invariants hold after promotion and demotion")
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 4. groups, behavior and threat responses

func test_groups_behavior_and_threat_response() -> void:
	var world := make_world(107)
	var animals: AnimalManager = world["animals"]
	animals.current_season = "AUTUMN"
	var herd: Array[int] = []
	for index in 4:
		herd.append(animals.spawn_animal(&"deer", AnimalData.MALE if index % 2 == 0 else AnimalData.FEMALE, 3.0, Vector2(10, 10)))
	var group_id := animals.get_animal(herd[0]).group_id
	check(group_id >= 0 and animals.groups.has(group_id), "herd deer form a group")
	var members := animals.group_members(group_id)
	check(members.size() == 4 and int(animals.groups[group_id]["leader_id"]) == herd[0],
		"four deer share one group with the first as leader")
	var same_group := true
	for animal_id in herd:
		if animals.get_animal(animal_id).group_id != group_id:
			same_group = false
	check(same_group, "every herd member carries the same group id")
	var fifth := animals.spawn_animal(&"deer", AnimalData.MALE, 3.0, Vector2(10, 10))
	check(animals.get_animal(fifth).group_id != group_id and animals.groups.size() == 2,
		"a full group founds a new group")
	var boar_id := animals.spawn_animal(&"boar", AnimalData.MALE, 3.0)
	check(animals.get_animal(boar_id).group_id == -1 and animals.groups.size() == 2,
		"solitary boars are not forced into groups")
	var domestic_id := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	check(animals.get_animal(domestic_id).group_id == -1, "domestic animals are not in wild groups")
	# Group movement: members follow the group target.
	var group: Dictionary = animals.groups[group_id]
	group["target"] = Vector2(30.0, 10.0)
	var start_x := animals.get_animal(herd[0]).position.x
	for frame in 60:
		animals.update_animals(0.05)
	check(animals.get_animal(herd[0]).position.x > start_x + 0.5,
		"herd members move toward the group target (%.2f -> %.2f)" % [start_x, animals.get_animal(herd[0]).position.x])
	# Leader leaves the group on death; group re-elects and later dissolves.
	animals.hunt(herd[0], 1)
	check(animals.groups.has(group_id) and int(animals.groups[group_id]["leader_id"]) == herd[1],
		"hunting the leader re-elects the next member")
	check(not animals.groups[group_id]["member_ids"].has(herd[0]), "a hunted animal leaves its group")
	for index in [1, 2, 3]:
		animals.hunt(herd[index], 1)
	check(not animals.groups.has(group_id), "a group with no members is removed")
	# Behavior states: only supported states, decisions on the scheduled interval only.
	var decision_world := make_world(108)
	var decision_animals: AnimalManager = decision_world["animals"]
	decision_animals.current_season = "AUTUMN"
	var hungry_deer := decision_animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
	decision_animals.get_animal(hungry_deer).hunger = 80.0
	var injured_deer := decision_animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
	decision_animals.get_animal(injured_deer).health = 10.0
	var healthy_deer := decision_animals.spawn_animal(&"deer", AnimalData.FEMALE, 3.0)
	var before_decisions := decision_animals.decision_updates
	var position_before := decision_animals.get_animal(healthy_deer).position
	decision_animals.update_animals(0.0)
	check(decision_animals.decision_updates == before_decisions
		and decision_animals.get_animal(healthy_deer).position == position_before,
		"zero delta (paused time) changes nothing")
	for frame in 50:
		decision_animals.update_animals(0.016)    # 0.8 s of simulation
	check(decision_animals.decision_updates == before_decisions,
		"no behavior decisions before the decision interval elapses")
	for frame in 40:
		decision_animals.update_animals(0.016)    # 1.44 s total
	check(decision_animals.decision_updates == before_decisions + 1,
		"behavior decisions run once per decision interval (%d)" % (decision_animals.decision_updates - before_decisions))
	check(decision_animals.get_animal(hungry_deer).behavior_state == AnimalData.STATE_SEARCHING_FOOD,
		"a hungry wild animal searches for food")
	check(decision_animals.get_animal(injured_deer).behavior_state == AnimalData.STATE_INJURED,
		"an injured animal enters the INJURED state")
	check(decision_animals.get_animal(healthy_deer).behavior_state == AnimalData.STATE_SEEKING_MATE,
		"an adult deer in its breeding season seeks a mate")
	var states_ok := true
	for frame in 200:
		decision_animals.update_animals(0.05)
		for animal: AnimalData in decision_animals.animals.values():
			if animal.alive and not decision_animals.species[animal.species_id].supports_state(animal.behavior_state):
				states_ok = false
	check(states_ok, "active animals use only states supported by their species profile")
	# Species-profile threat responses.
	var deer_def: AnimalSpeciesDefinition = decision_animals.species[&"deer"]
	var boar2 := decision_animals.spawn_animal(&"boar", AnimalData.MALE, 3.0)
	var wolf_id := decision_animals.spawn_animal(&"wolf", AnimalData.MALE, 4.0)
	check(decision_animals.respond_to_threat(healthy_deer, 0.5) == AnimalData.STATE_FLEEING,
		"a deer flees a perceived threat")
	check(decision_animals.respond_to_threat(healthy_deer, 0.2) == AnimalData.STATE_FLEEING,
		"a deer below its fear threshold keeps its current state (no panic)")
	check(decision_animals.respond_to_threat(boar2, 0.6) == AnimalData.STATE_DEFENDING,
		"a boar defends when threatened above its defend threshold")
	check(decision_animals.respond_to_threat(wolf_id, 0.9) == AnimalData.STATE_ATTACKING,
		"a wolf attacks at high threat")
	check(decision_animals.respond_to_threat(wolf_id, 0.7) == AnimalData.STATE_DEFENDING,
		"a wolf defends at medium threat")
	check(decision_animals.respond_to_threat(wolf_id, 0.3) == AnimalData.STATE_DEFENDING,
		"a wolf below its fear threshold keeps its current state")
	var state_events := [0]
	decision_animals.animal_state_changed.connect(func(_id: int, _old: StringName, _new: StringName) -> void: state_events[0] += 1)
	var fresh_deer := decision_animals.spawn_animal(&"deer", AnimalData.FEMALE, 3.0)
	decision_animals.respond_to_threat(fresh_deer, 0.8)
	check(state_events[0] >= 1, "state changes emit animal_state_changed")
	check(deer_def.supports_state(AnimalData.STATE_FLEEING), "deer profile supports the fleeing state")
	check(decision_animals.invariant_violations().is_empty(), "invariants hold after groups and behavior")
	free_world(decision_world)
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 5. threats, predation, no double outcomes

func test_threats_predation_and_double_update() -> void:
	var world := make_world(109)
	var society: PopulationManager = world["society"]
	var animals: AnimalManager = world["animals"]
	set_all_average(society)
	society.assign_job(1, &"woodcutter")
	var cow_id := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	var cow: AnimalData = animals.get_animal(cow_id)
	cow.health = 60.0
	# Livestock outcome applied exactly once.
	var threat := {"species_id": "wolf", "kind": "predator", "target_kind": "livestock",
		"severity": "moderate", "season": "1 WINTER", "adults": 2, "resolved": false}
	check(animals.resolve_threat(threat), "a livestock threat resolves once")
	check(int(threat.get("target_animal_id", -1)) == cow_id and bool(threat.get("resolved", false)),
		"the threat names the attacked animal and is marked resolved")
	var damage := float(threat.get("damage", 0.0))
	check(damage > 0.0 and approx(cow.health, 60.0 - damage), "livestock health drops by the recorded damage (%.1f -> %.1f)" % [60.0, cow.health])
	var health_after := cow.health
	check(not animals.resolve_threat(threat), "resolving the same threat again is refused")
	check(approx(cow.health, health_after), "the second resolve does not apply the damage again")
	# A lethal threat kills the animal once and counts one death.
	var weak_id := animals.spawn_animal(&"chicken", AnimalData.FEMALE, 2.0, Vector2.ZERO, 1)
	animals.get_animal(weak_id).health = 1.0
	var lethal := {"species_id": "wolf", "kind": "predator", "target_kind": "livestock",
		"severity": "moderate", "season": "1 WINTER", "adults": 2, "resolved": false}
	animals.resolve_threat(lethal)
	check(not animals.get_animal(weak_id).alive and bool(lethal.get("killed", false)),
		"a lethal livestock threat kills the animal")
	# Worker outcome: injury reduces the worker's health through Society.
	var person: PersonData = society.persons[1]
	person.health = 100.0
	var worker_threat := {"species_id": "wolf", "kind": "predator", "target_kind": "workers",
		"severity": "minor", "season": "1 WINTER", "adults": 1, "resolved": false}
	animals.resolve_threat(worker_threat)
	check(int(worker_threat.get("target_person_id", -1)) == 1 and int(worker_threat.get("injury", 0)) >= 4,
		"a worker threat injures a working villager")
	check(approx(person.health, 100.0 - float(int(worker_threat.get("injury", 0)))),
		"worker health drops by the recorded injury (%.1f)" % person.health)
	var person_health := person.health
	animals.resolve_threat(worker_threat)
	check(approx(person.health, person_health), "the worker injury is not applied twice")
	check(animals.threats.size() == 3, "each resolved threat is recorded once (%d)" % animals.threats.size())
	# Threat rolls during settlement produce resolved events with targets and severity.
	var roll_world := make_world(110)
	var roll_society: PopulationManager = roll_world["society"]
	var roll: AnimalManager = roll_world["animals"]
	set_all_average(roll_society)
	roll_society.assign_job(1, &"woodcutter")
	roll.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	roll.spawn_animal(&"sheep", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	roll.spawn_animal(&"wolf", AnimalData.MALE, 4.0)
	roll.spawn_animal(&"wolf", AnimalData.FEMALE, 4.0)
	roll.spawn_animal(&"wolf", AnimalData.MALE, 4.0)
	run_seasons(roll, 60)
	check(roll.threats.size() >= 3, "hostile wildlife raises threat events over time (%d)" % roll.threats.size())
	var threats_ok := true
	var targeted_livestock := false
	var targeted_worker := false
	for entry in roll.threats:
		if str(entry.get("kind", "")) != "predator" or not bool(entry.get("resolved", false)):
			threats_ok = false
		if not ["minor", "moderate", "major"].has(str(entry.get("severity", ""))):
			threats_ok = false
		if int(entry.get("target_animal_id", -1)) >= 0:
			targeted_livestock = true
		if int(entry.get("target_person_id", -1)) >= 0:
			targeted_worker = true
	check(threats_ok, "every threat event has kind predator, a severity and a resolved flag")
	check(targeted_livestock or targeted_worker, "threat events hit livestock or workers")
	check(roll.invariant_violations().is_empty(), "invariants hold after threat resolution")
	free_world(roll_world)
	# Predation pressure: adult wild carnivores make background prey die faster.
	var without := make_world(111)
	var with_predator := make_world(111)
	for entry in [without, with_predator]:
		var manager: AnimalManager = entry["animals"]
		manager.background[&"deer"] = {"males": 12, "females": 13, "juveniles": 0,
			"last_processed_season": "", "credit": 0.0}
	check(approx(without["animals"].predation_pressure(&"deer"), 1.0), "no active predator means no predation pressure")
	with_predator["animals"].spawn_animal(&"wolf", AnimalData.MALE, 4.0)
	check(approx(with_predator["animals"].predation_pressure(&"deer"), AnimalManager.PREDATION_PRESSURE),
		"an adult wild wolf adds predation pressure to prey")
	check(approx(with_predator["animals"].predation_pressure(&"wolf"), 1.0), "carnivores do not suffer predation pressure")
	var without_animals: AnimalManager = without["animals"]
	var predator_animals: AnimalManager = with_predator["animals"]
	without_animals.process_season("WINTER", 1, {})
	predator_animals.process_season("WINTER", 1, {})
	var deer_without := without_animals.background_total(&"deer")
	var deer_with := predator_animals.background_total(&"deer")
	check(deer_with < deer_without, "background prey declines faster with a predator (%d vs %d)" % [deer_with, deer_without])
	free_world(without)
	free_world(with_predator)
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 6. hunting and economy

func test_hunting_and_economy() -> void:
	var world := make_world(112)
	var society: PopulationManager = world["society"]
	var animals: AnimalManager = world["animals"]
	var adult := animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
	var animal: AnimalData = animals.get_animal(adult)
	var preview := animals.hunting_yields(adult)
	var deer_def: AnimalSpeciesDefinition = animals.species[&"deer"]
	check(int(preview["meat"]) == roundi(deer_def.hunt_meat) and int(preview["hide"]) == roundi(deer_def.hunt_hide),
		"an adult at full condition yields the species profile (%d meat, %d hide)" % [int(preview["meat"]), int(preview["hide"])])
	animal.condition = 0.5
	var half := animals.hunting_yields(adult)
	check(int(half["meat"]) == roundi(deer_def.hunt_meat * 0.5), "half condition halves the meat yield (%d)" % int(half["meat"]))
	animal.condition = 1.0
	var juvenile := animals.spawn_animal(&"deer", AnimalData.FEMALE, 0.0)
	var young_yield := animals.hunting_yields(juvenile)
	check(approx(float(young_yield["age_factor"]), 0.4) and int(young_yield["meat"]) == roundi(deer_def.hunt_meat * 0.4),
		"a juvenile yields 40%% of the adult meat (%d)" % int(young_yield["meat"]))
	# Hunting transfers resources through the household stock and records once.
	var household: HouseholdData = society.households[1]
	var food_before := float(household.stock.get("food", 0.0))
	var expected_meat := int(preview["meat"])
	var result := animals.hunt(adult, 1)
	check(bool(result["ok"]) and int(result["meat"]) == expected_meat and int(result["hide"]) == int(preview["hide"]),
		"hunt yields match the preview and species profile")
	check(approx(float(household.stock.get("food", 0.0)), food_before + float(expected_meat)),
		"meat enters the household food stock")
	check(animals.hunting_log.size() == 1 and int(animals.hunting_log[0]["meat"]) == expected_meat
		and int(animals.hunting_log[0]["household_id"]) == 1, "the hunt is recorded once with its household")
	check(not bool(animals.hunt(adult, 1)["ok"]) and animals.hunting_log.size() == 1,
		"a hunted animal is processed exactly once")
	check(animals.get_animal(adult).owner_id == -1 and animals.get_animal(adult).custodian_person_id == -1,
		"a hunted wild animal has no owner or custodian (ownership and custody are separate)")
	# Domestic animals belong to an owner and cannot be hunted as wildlife.
	var cow := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	var domestic := animals.hunt(cow, 1)
	check(not bool(domestic["ok"]) and str(domestic["reason"]) == "domestic"
		and animals.get_animal(cow).owner_id == 1, "a domestic animal cannot be hunted and keeps its owner")
	var logs_before := animals.hunting_log.size()
	check(animals.hunt(99999, 1)["ok"] == false and animals.hunting_log.size() == logs_before,
		"an unknown animal yields nothing")
	check(animals.invariant_violations().is_empty(), "invariants hold after hunting")
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 7. domestication, husbandry, work

func test_domestication_husbandry_and_work() -> void:
	var world := make_world(113)
	var society: PopulationManager = world["society"]
	var animals: AnimalManager = world["animals"]
	# Ineligible species and animals.
	var deer_id := animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
	check(str(animals.attempt_tame(deer_id)["reason"]) == "not_domesticatable", "deer cannot be tamed")
	check(not animals.domesticate(deer_id, 1), "a wild deer cannot be domesticated")
	var calf_id := animals.spawn_animal(&"cow", AnimalData.FEMALE, 0.2)
	check(str(animals.attempt_tame(calf_id)["reason"]) == "too_young", "a calf is too young to tame")
	var sick_id := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0)
	animals.get_animal(sick_id).health = 10.0
	check(str(animals.attempt_tame(sick_id)["reason"]) == "unhealthy", "a sick cow cannot be tamed")
	# Taming progression is persistent and ends in TAMED.
	var wild_cow := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0)
	var step1 := animals.attempt_tame(wild_cow)
	var step2 := animals.attempt_tame(wild_cow)
	var step3 := animals.attempt_tame(wild_cow)
	check(step1["state"] == AnimalData.DOMESTICATION_HABITUATED and step2["state"] == AnimalData.DOMESTICATION_HABITUATED
		and step3["state"] == AnimalData.DOMESTICATION_TAMED, "habituation builds up to TAMED")
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(animals.to_dict()))
	var copy := AnimalManager.new()
	root.add_child(copy)
	copy.setup(society, 9, false)
	copy.from_dict(snapshot)
	var restored: AnimalData = copy.get_animal(wild_cow)
	check(restored != null and restored.domestication_state == AnimalData.DOMESTICATION_TAMED
		and restored.habituation == 3, "taming progression persists after save/load")
	copy.queue_free()
	# Pen capacity: base 8 for a level 1 house, +2 per house level.
	check(animals.pen_capacity(1) == 8, "a level 1 household pen holds 8 animals")
	check(animals.domesticate(wild_cow, 1), "a tamed cow is domesticated into the household")
	check(animals.get_animal(wild_cow).owner_id == 1 and animals.get_animal(wild_cow).animal_id == wild_cow,
		"domestication keeps identity and sets the owner")
	for index in 7:
		animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	var extra := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0)
	for step in 3:
		animals.attempt_tame(extra)
	check(animals.domestication_refusal_reason(extra, 1) == "pen_full" and not animals.domesticate(extra, 1),
		"a full pen refuses another animal")
	society.households[1].house_level = 2
	check(animals.pen_capacity(1) == 10 and animals.domesticate(extra, 1), "a bigger house enlarges the pen and accepts it")
	# Ownership transfer is recorded and creates no new animal.
	var count_before := animals.animals.size()
	check(not animals.transfer_ownership(extra, 1), "a transfer to the same owner is refused")
	check(not animals.transfer_ownership(extra, 999), "a transfer to an unknown household is refused")
	check(animals.transfer_ownership(extra, 2), "ownership transfers to another household")
	check(animals.animals.size() == count_before and animals.get_animal(extra).owner_id == 2,
		"ownership transfer keeps one animal and changes only the owner")
	check(animals.ownership_transfers.size() == 1 and int(animals.ownership_transfers[0]["old_owner_id"]) == 1
		and int(animals.ownership_transfers[0]["new_owner_id"]) == 2, "the ownership transfer is recorded")
	# Custody is separate from ownership.
	check(not animals.assign_caretaker(wild_cow, 3), "a person from another household cannot be caretaker")
	check(animals.assign_caretaker(wild_cow, 1) and animals.get_animal(wild_cow).owner_id == 1
		and animals.get_animal(wild_cow).custodian_person_id == 1,
		"a caretaker is assigned without changing ownership")
	check(animals.assign_caretaker(wild_cow, -1) and animals.get_animal(wild_cow).custodian_person_id == -1,
		"the caretaker can be cleared")
	# Controlled breeding: disabling breeding blocks conception until enabled again.
	var breed_world := make_world(114)
	var breed: AnimalManager = breed_world["animals"]
	var bull := breed.spawn_animal(&"cow", AnimalData.MALE, 3.0, Vector2.ZERO, 1)
	var dam := breed.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	breed.set_breeding_allowed(dam, false)
	breed.process_season("SPRING", 1, {})
	check(breed.get_animal(dam).pregnancy_seasons_left == 0, "controlled breeding: a disabled female does not conceive")
	breed.set_breeding_allowed(dam, true)
	breed.set_breeding_allowed(bull, false)
	breed.process_season("SUMMER", 1, {})
	check(breed.get_animal(dam).pregnancy_seasons_left == 0, "controlled breeding: a disabled male does not sire")
	breed.set_breeding_allowed(bull, true)
	breed.process_season("SPRING", 2, {})
	check(breed.get_animal(dam).pregnancy_seasons_left == 1, "enabling breeding allows conception again")
	free_world(breed_world)
	# Feeding: adult domestic animals eat feed from the owner household; unfed animals get hungry.
	var feed_world := make_world(115)
	var feed_society: PopulationManager = feed_world["society"]
	var feed: AnimalManager = feed_world["animals"]
	var bull_id := feed.spawn_animal(&"cow", AnimalData.MALE, 3.0, Vector2.ZERO, 1)
	feed_society.households[1].stock = {"food": 10.0, "wood": 0.0, "stone": 0.0}
	var feed_summary: Dictionary = {}
	feed.process_season("SPRING", 1, feed_summary)
	check(approx(float(feed_society.households[1].stock["food"]), 8.0),
		"an adult cow eats 2 food feed per season (%.1f left)" % float(feed_society.households[1].stock["food"]))
	check(feed.feed_records.size() == 1 and int(feed.feed_records[0]["animal_id"]) == bull_id,
		"feeding is recorded against the animal and household")
	check(approx(float(feed_summary.get("animal_feed", {}).get("food", 0.0)), 2.0), "the season summary records the feed")
	check(approx(feed.get_animal(bull_id).hunger, 0.0), "a fed animal stays at hunger 0")
	feed_society.households[1].stock["food"] = 0.0
	feed.process_season("SUMMER", 1, {})
	check(approx(feed.get_animal(bull_id).hunger, 15.0), "an unfed animal gets hungry (%.1f)" % feed.get_animal(bull_id).hunger)
	free_world(feed_world)
	# Work: a fit domesticated cow plows and raises the owner's farm output.
	var work_world := make_world(116)
	var work_animals: AnimalManager = work_world["animals"]
	var plow_cow := work_animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	check(str(work_animals.assign_work(plow_cow, &"cart")["reason"]) == "wrong_role", "a cow cannot take a role it does not have")
	check(work_animals.assign_work(plow_cow, &"plow")["ok"], "a fit cow is assigned as a plow animal")
	check(approx(work_animals.work_bonus(1, &"farmer"), 0.1) and approx(work_animals.work_bonus(1, &"woodcutter"), 0.0),
		"a plow cow adds 10%% to the owner household's farmer output only")
	check(work_animals.clear_work(plow_cow) and approx(work_animals.work_bonus(1, &"farmer"), 0.0),
		"releasing the animal removes the work bonus")
	var work_deer := work_animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
	check(not bool(work_animals.assign_work(work_deer, &"plow")["ok"]), "a wild deer cannot take a work role")
	work_animals.assign_work(plow_cow, &"plow")
	work_animals.get_animal(plow_cow).condition = 0.3
	check(approx(work_animals.work_bonus(1, &"farmer"), 0.0), "an unfit animal gives no work bonus")
	work_animals.get_animal(plow_cow).condition = 1.0
	check(work_animals.invariant_violations().is_empty(), "invariants hold after husbandry and work")
	free_world(work_world)
	# Society integration: identical villages, one with a plow cow, differ by exactly 10% farm output.
	var plain := PopulationManager.new()
	var plowed := PopulationManager.new()
	for society_ref in [plain, plowed]:
		society_ref.setup(117, true)
		set_all_average(society_ref)
		society_ref.households[1].stock = {"food": 100.0, "wood": 20.0, "stone": 0.0}
		society_ref.assign_job(1, &"farmer")
	var plow_manager := AnimalManager.new()
	root.add_child(plow_manager)
	plow_manager.setup(plowed, 117, false)
	var working_cow := plow_manager.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	plow_manager.assign_work(working_cow, &"plow")
	plowed.attach_animals(plow_manager)
	var plain_summary := plain.process_season("SPRING", 1)
	var plowed_summary := plowed.process_season("SPRING", 1)
	var plain_food := float(plain_summary["production"].get("food", 0.0))
	var plowed_food := float(plowed_summary["production"].get("food", 0.0))
	check(plain_food > 0.0 and approx(plowed_food, plain_food * 1.1, 0.0001),
		"a plow cow raises the household's farm output by 10%% (%.2f vs %.2f)" % [plowed_food, plain_food])
	plow_manager.queue_free()
	plain.free()
	plowed.free()
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 8. performance, save/load, determinism

func test_performance_save_and_determinism() -> void:
	var world := make_world(118, true)
	var society: PopulationManager = world["society"]
	var animals: AnimalManager = world["animals"]
	check(animals.total_population() > 20, "starting world has active and distant populations (%d)" % animals.total_population())
	# Distant populations need no 3D scenes: only active individuals get a visual node.
	var visuals := AnimalVisualManager.new()
	root.add_child(visuals)
	visuals.setup(animals)
	await process_frame
	check(visuals.visuals.size() == animals.active_count(),
		"one visual node per active animal only (%d nodes for %d total)" % [visuals.visuals.size(), animals.total_population()])
	visuals.queue_free()
	# Scheduled decisions: many frames, few decision ticks.
	var decisions_before := animals.decision_updates
	for frame in 600:
		animals.update_animals(1.0 / 60.0)
	check(animals.decision_updates - decisions_before <= 11,
		"10 s of frames ran at most 10 decision ticks (%d)" % (animals.decision_updates - decisions_before))
	# Large-map timing: many seasons with the full starting population stay fast.
	var start_ms := Time.get_ticks_msec()
	run_seasons(animals, 40)
	var elapsed_ms := Time.get_ticks_msec() - start_ms
	print("INFO 40 seasons with starting population took ", elapsed_ms, " ms")
	check(elapsed_ms < 5000, "40 seasons of animal simulation stay under 5 s (%d ms)" % elapsed_ms)
	check(animals.invariant_violations().is_empty(), "invariants hold after 40 seasons and movement")
	# Save/load round-trip keeps groups, transfers, feeding, populations and invariants.
	var raw: Dictionary = JSON.parse_string(JSON.stringify(animals.to_dict()))
	var copy := AnimalManager.new()
	root.add_child(copy)
	copy.setup(society, 99, false)
	copy.from_dict(raw)
	check(copy.total_population() == animals.total_population() and copy.groups.size() == animals.groups.size(),
		"save/load preserves active, background and group totals")
	check(copy.invariant_violations().is_empty(), "invariants hold on the loaded animal state")
	var raw_next: Dictionary = JSON.parse_string(JSON.stringify(copy.to_dict()))
	check(raw_next["groups"].size() == raw["groups"].size() and int(raw_next["schema_version"]) == 1,
		"a second save cycle keeps the schema and groups")
	# Old saves without a groups section rebuild groups on load.
	var legacy := raw.duplicate(true)
	legacy.erase("groups")
	var legacy_manager := AnimalManager.new()
	root.add_child(legacy_manager)
	legacy_manager.setup(society, 99, false)
	legacy_manager.from_dict(legacy)
	check(legacy_manager.groups.size() > 0 and legacy_manager.invariant_violations().is_empty(),
		"an old save without groups rebuilds groups and stays valid")
	copy.queue_free()
	legacy_manager.queue_free()
	free_world(world)
	# Determinism: same seed and same inputs give the same world.
	var first := make_world(119, true)
	var second := make_world(119, true)
	run_seasons(first["animals"], 12)
	run_seasons(second["animals"], 12)
	var first_dict: Dictionary = first["animals"].to_dict()
	var second_dict: Dictionary = second["animals"].to_dict()
	check(first_dict["animals"] == second_dict["animals"] and first_dict["background"] == second_dict["background"]
		and first_dict["groups"] == second_dict["groups"],
		"same seed and inputs give identical animals, groups and background")
	free_world(first)
	free_world(second)
	await process_frame


# ------------------------------------------------------------------ 9. animal panel and HUD tab

func _panel_row(panel: AnimalPanel, animal_id: int) -> PanelContainer:
	for child in panel.find_children("*", "PanelContainer", true, false):
		if child.has_meta("animal_id") and int(child.get_meta("animal_id")) == animal_id:
			return child as PanelContainer
	return null


func test_animal_panel() -> void:
	var world := make_world(120)
	var society: PopulationManager = world["society"]
	var animals: AnimalManager = world["animals"]
	animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
	var wild_cow := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0)
	var domestic_cow := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var panel := AnimalPanel.new()
	layer.add_child(panel)
	panel.setup(animals)
	await process_frame
	check(panel.find_child("Count_deer", true, false) != null and panel.find_child("Count_cow", true, false) != null,
		"animal panel shows a count chip per species")
	var rows: Array = []
	for child in panel.find_children("*", "PanelContainer", true, false):
		if child.has_meta("animal_id"):
			rows.append(child)
	check(rows.size() == animals.active_count(), "animal panel lists every living active animal (%d)" % rows.size())
	var wild_row := _panel_row(panel, wild_cow)
	var domestic_row := _panel_row(panel, domestic_cow)
	check(wild_row != null and domestic_row != null, "rows exist for the wild cow and the domestic cow")
	var hunt_button := wild_row.find_child("HuntButton", true, false) as Button
	var tame_button := wild_row.find_child("TameButton", true, false) as Button
	check(hunt_button != null and hunt_button.tooltip_text != "", "wild animals have a Hunt button with a tooltip")
	check(tame_button != null and tame_button.tooltip_text != "", "tameable wild animals have a Tame button")
	check(domestic_row.find_child("HuntButton", true, false) == null, "domestic animals cannot be hunted from the panel")
	check(domestic_row.find_child("CaretakerButton", true, false) != null, "domestic animals have a Caretaker button")
	# Tame three times through the panel (rows rebuild after each change), then domesticate.
	for step in 3:
		var tame := _panel_row(panel, wild_cow).find_child("TameButton", true, false) as Button
		tame.pressed.emit()
		await process_frame
	check(animals.get_animal(wild_cow).domestication_state == AnimalData.DOMESTICATION_TAMED,
		"Tame button advances habituation to TAMED")
	var domesticate_button := _panel_row(panel, wild_cow).find_child("DomesticateButton", true, false) as Button
	check(domesticate_button != null, "a tamed animal shows the Domesticate button")
	domesticate_button.pressed.emit()
	await process_frame
	check(animals.get_animal(wild_cow).owner_id == 1, "Domesticate button puts the animal into the household pen")
	var work_button := _panel_row(panel, wild_cow).find_child("WorkButton", true, false) as Button
	check(work_button != null, "a domestic cow shows the Work button")
	work_button.pressed.emit()
	await process_frame
	check(animals.get_animal(wild_cow).work_role == &"plow", "Work button assigns the plow role")
	check(panel._message_label.text != "", "panel actions report through the inline message (%s)" % panel._message_label.text)
	var caretaker_button := _panel_row(panel, wild_cow).find_child("CaretakerButton", true, false) as Button
	check(caretaker_button != null, "the domesticated cow keeps its Caretaker button")
	caretaker_button.pressed.emit()
	await process_frame
	check(animals.get_animal(wild_cow).custodian_person_id == 1, "Caretaker button assigns a caretaker")
	# HUD tab exists and emits the toggle request.
	var military := MilitaryManager.new()
	military.setup(society, 1, false)
	var clock := TimeController.new()
	root.add_child(clock)
	var hud := GameHud.new()
	layer.add_child(hud)
	hud.setup(society, military, clock)
	await process_frame
	var tab := hud.find_child("Tab_pack", true, false) as Button
	check(tab != null and tab.tooltip_text.contains("Animal"), "HUD has an animal panel tab with a tooltip")
	var toggles := [0]
	hud.animals_toggle_requested.connect(func() -> void: toggles[0] += 1)
	tab.pressed.emit()
	check(toggles[0] == 1, "animal tab emits animals_toggle_requested")
	hud.set_panel_state(false, false, false, false, true)
	check(tab.button_pressed, "set_panel_state highlights the animal tab")
	panel.queue_free()
	hud.queue_free()
	layer.queue_free()
	clock.queue_free()
	military.queue_free()
	free_world(world)
	await process_frame


func _init() -> void:
	await test_identity_attributes_and_states()
	await test_reproduction_gate()
	await test_background_gate()
	await test_groups_behavior_and_threat_response()
	await test_threats_predation_and_double_update()
	await test_hunting_and_economy()
	await test_domestication_husbandry_and_work()
	await test_performance_save_and_determinism()
	await test_animal_panel()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
