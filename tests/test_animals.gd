extends SceneTree
## Headless checks for M05 Animal System: species resources, identity, hunting, reproduction,
## natural mortality, background populations, promotion/demotion, domestication, products,
## threats and save/load.
## Run: godot --headless --path . --script res://tests/test_animals.gd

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
	var animals := AnimalManager.new()
	root.add_child(animals)
	animals.setup(society, seed_value, false)
	return {"society": society, "animals": animals}


func free_world(world: Dictionary) -> void:
	var animals: AnimalManager = world["animals"]
	var society: PopulationManager = world["society"]
	animals.queue_free()
	society.queue_free()


func run_seasons(animals: AnimalManager, count: int, start_year: int = 1, start_index: int = 0) -> void:
	for step in count:
		var index := start_index + step
		var year := start_year + index / 4
		var season_name: String = SEASONS[index % 4]
		animals.process_season(season_name, year, {})


# ------------------------------------------------------------------ 1. species, identity, hunting

func test_species_identity_and_hunting() -> void:
	var world := make_world(1)
	var society: PopulationManager = world["society"]
	var animals: AnimalManager = world["animals"]
	check(animals.species.size() == 7, "7 species definitions loaded (%d)" % animals.species.size())
	var models_ok := true
	for species_id in animals.species:
		var definition: AnimalSpeciesDefinition = animals.species[species_id]
		if definition.model_key == "" or not ResourceLoader.exists("res://assets/models/%s.glb" % definition.model_key):
			models_ok = false
		if definition.habitat_capacity <= 0 or definition.base_health <= 0.0:
			models_ok = false
	check(models_ok, "every species has a model GLB, habitat capacity and base attributes")
	check(animals.species[&"deer"].category == &"herbivore" and animals.species[&"wolf"].category == &"carnivore"
		and animals.species[&"cow"].category == &"domestic", "species carry ecological categories")
	check(animals.species[&"deer"].breeds_in("AUTUMN") and not animals.species[&"deer"].breeds_in("SPRING"),
		"breeding seasons come from the species definition")
	var male_id := animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
	var juvenile_id := animals.spawn_animal(&"deer", AnimalData.FEMALE, 0.0)
	var senior_id := animals.spawn_animal(&"deer", AnimalData.MALE, 9.0)
	check(male_id > 0 and juvenile_id > 0 and senior_id > 0, "spawned animals get ids")
	check(male_id != juvenile_id and juvenile_id != senior_id, "animal ids are unique")
	check(animals.active_count(&"deer") == 3, "active count tracks living animals")
	check(animals.get_animal(male_id).life_stage(animals.species[&"deer"]) == AnimalData.STAGE_ADULT,
		"age 3 deer is ADULT")
	check(animals.get_animal(juvenile_id).life_stage(animals.species[&"deer"]) == AnimalData.STAGE_JUVENILE,
		"age 0 deer is JUVENILE")
	check(animals.get_animal(senior_id).life_stage(animals.species[&"deer"]) == AnimalData.STAGE_SENIOR,
		"age 9 deer is SENIOR")
	var strengths := {}
	for index in 6:
		var extra_id := animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
		strengths[animals.get_animal(extra_id).strength] = true
	check(strengths.size() > 1, "two animals of the same species can have different attributes")
	check(animals.spawn_animal(&"unknown", AnimalData.MALE) == -1, "unknown species is rejected")
	# Hunting yields, exactly once, recorded and transferred to the household
	var household: HouseholdData = society.households[1]
	var food_before := float(household.stock.get("food", 0.0))
	var result := animals.hunt(male_id, 1)
	check(bool(result["ok"]) and int(result["meat"]) > 0, "hunting yields meat (%d)" % int(result["meat"]))
	check(float(household.stock.get("food", 0.0)) == food_before + float(int(result["meat"])),
		"hunting meat enters the household food stock")
	check(animals.get_animal(male_id).behavior_state == AnimalData.STATE_DEAD and not animals.get_animal(male_id).alive,
		"hunted animal is dead")
	var second := animals.hunt(male_id, 1)
	check(not bool(second["ok"]) and str(second["reason"]) == "not_alive", "a hunted animal is processed exactly once")
	check(animals.hunting_log.size() == 1, "hunting log records the single kill")
	check(animals.active_count(&"deer") == 8, "dead animals are excluded from the active count")
	var cow_id := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	var domestic_hunt := animals.hunt(cow_id, 1)
	check(not bool(domestic_hunt["ok"]) and str(domestic_hunt["reason"]) == "domestic",
		"domestic animals cannot be hunted as wildlife")
	# Save/load round trip
	var raw: Variant = JSON.parse_string(JSON.stringify(animals.to_dict()))
	var copy := AnimalManager.new()
	root.add_child(copy)
	copy.setup(society, 99, false)
	copy.from_dict(raw)
	check(copy.animals.size() == animals.animals.size(), "all animal records survive JSON save/load")
	var restored: AnimalData = copy.get_animal(male_id)
	check(restored != null and restored.sex == AnimalData.MALE and not restored.alive
		and restored.behavior_state == AnimalData.STATE_DEAD, "identity, sex and death state persist")
	var alive_id := senior_id
	var original: AnimalData = animals.get_animal(alive_id)
	var copied: AnimalData = copy.get_animal(alive_id)
	check(copied != null and copied.sex == original.sex and absf(copied.age_seasons - original.age_seasons) < 0.001
		and absf(copied.health - original.health) < 0.001 and absf(copied.strength - original.strength) < 0.001
		and copied.life_stage(copy.species[&"deer"]) == original.life_stage(animals.species[&"deer"]),
		"age, health, strength and life stage persist")
	check(copy.hunting_log.size() == 1 and copy.total_population() == animals.total_population(),
		"hunting log and population totals persist")
	copy.queue_free()
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 2. reproduction and ecology

func test_reproduction_and_mortality() -> void:
	var world := make_world(2)
	var animals: AnimalManager = world["animals"]
	var male_id := animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
	var female_id := animals.spawn_animal(&"deer", AnimalData.FEMALE, 3.0)
	var female: AnimalData = animals.get_animal(female_id)
	var summary: Dictionary = {}
	animals.process_season("AUTUMN", 1, summary)
	check(female.pregnancy_seasons_left == 1, "eligible deer conceive in their breeding season")
	check(animals.active_count(&"deer") == 2 and int(summary.get("animal_births", 0)) == 0,
		"no birth in the season of conception")
	animals.process_season("AUTUMN", 1, {})
	check(female.pregnancy_seasons_left == 1 and animals.active_count(&"deer") == 2,
		"same season label is not applied twice")
	summary = {}
	animals.process_season("WINTER", 1, summary)
	check(animals.active_count(&"deer") == 3, "gestation completes with one offspring")
	check(int(summary.get("animal_births", 0)) == 1, "birth is reported in the season summary")
	var calf: AnimalData = null
	for animal: AnimalData in animals.animals.values():
		if animal.animal_id != male_id and animal.animal_id != female_id:
			calf = animal
	check(calf != null and calf.parent_ids == [male_id, female_id], "offspring records both parent ids")
	check(calf != null and calf.age_seasons == 0.0 and calf.alive and calf.animal_id > female_id,
		"offspring is a new individual with a fresh unique id")
	check(female.pregnancy_seasons_left == 0, "mother is no longer pregnant")
	animals.process_season("WINTER", 1, {})
	check(animals.active_count(&"deer") == 3, "gestation does not complete twice for the same season")
	# Rabbits breed in spring/summer, not autumn
	var rabbit_male := animals.spawn_animal(&"rabbit", AnimalData.MALE, 2.0)
	var rabbit_female := animals.spawn_animal(&"rabbit", AnimalData.FEMALE, 2.0)
	animals.process_season("AUTUMN", 2, {})
	check(animals.get_animal(rabbit_female).pregnancy_seasons_left == 0, "rabbits do not conceive in autumn")
	animals.process_season("SPRING", 2, {})
	check(animals.get_animal(rabbit_female).pregnancy_seasons_left == 1, "rabbits conceive in spring")
	check(rabbit_male > 0, "rabbit male exists")
	# Natural mortality of old animals
	var old_ids: Array[int] = []
	for index in 12:
		old_ids.append(animals.spawn_animal(&"boar", AnimalData.MALE, 11.5))
	var death_summary: Dictionary = {}
	animals.process_season("SUMMER", 3, death_summary)
	check(int(death_summary.get("animal_deaths", 0)) >= 1, "senior animals die of old age")
	free_world(world)

	# Bounded population growth: rabbits stay within habitat capacity
	var growth_world := make_world(3)
	var growth: AnimalManager = growth_world["animals"]
	for index in 3:
		growth.spawn_animal(&"rabbit", AnimalData.MALE, 2.0)
		growth.spawn_animal(&"rabbit", AnimalData.FEMALE, 2.0)
	run_seasons(growth, 15)
	var rabbits := growth.total_population(&"rabbit")
	check(rabbits <= growth.species[&"rabbit"].habitat_capacity, "rabbit population stays within habitat capacity (%d)" % rabbits)
	check(rabbits > 0, "rabbit population does not collapse (%d)" % rabbits)
	free_world(growth_world)
	await process_frame


# ------------------------------------------------------------------ 3. background simulation and promotion

func test_background_and_promotion() -> void:
	var world := make_world(4)
	var animals: AnimalManager = world["animals"]
	animals.background[&"deer"] = {"males": 6, "females": 6, "juveniles": 0,
		"last_processed_season": "", "credit": 0.0}
	check(animals.background_total(&"deer") == 12 and animals.active_count(&"deer") == 0,
		"background population starts at 12 distant deer")
	run_seasons(animals, 12)
	var after := animals.background_total(&"deer")
	check(after != 12, "background population changes over elapsed seasons (%d -> %d)" % [12, after])
	check(after >= animals.species[&"deer"].background_min and after <= animals.species[&"deer"].habitat_capacity,
		"background population stays within bounds")
	# Rabbit background grows with credit accumulation in their breeding seasons
	animals.background[&"rabbit"] = {"males": 1, "females": 3, "juveniles": 0,
		"last_processed_season": "", "credit": 0.0}
	run_seasons(animals, 2, 4)
	check(animals.background_total(&"rabbit") > 4, "background rabbits grow in spring and summer (%d)" % animals.background_total(&"rabbit"))
	run_seasons(animals, 20, 4, 2)
	check(animals.background_total(&"rabbit") >= 1 and animals.background_total(&"rabbit") <= animals.species[&"rabbit"].habitat_capacity,
		"background rabbit growth is bounded by habitat capacity (%d)" % animals.background_total(&"rabbit"))
	# Promotion keeps the total population identical and creates distinct individuals
	var total_before := animals.total_population(&"deer")
	var background_before := animals.background_total(&"deer")
	var promoted := animals.promote(&"deer", 3)
	check(promoted.size() == 3, "promotion creates the requested individuals")
	check(animals.active_count(&"deer") == 3 and animals.background_total(&"deer") == background_before - 3,
		"promotion moves animals from background to active")
	check(animals.total_population(&"deer") == total_before, "promotion preserves the total population")
	var promoted_ok := true
	for animal_id in promoted:
		var animal: AnimalData = animals.get_animal(animal_id)
		if animal == null or not animal.alive or animal.simulation_level != AnimalData.LEVEL_ACTIVE:
			promoted_ok = false
	check(promoted_ok, "promoted animals are living active individuals with stable ids")
	# Demotion aggregates back without losing records
	var demote_id: int = promoted[0]
	var active_before := animals.active_count(&"deer")
	var background_mid := animals.background_total(&"deer")
	check(animals.demote(demote_id), "demotion accepts an adult wild individual")
	check(not animals.animals.has(demote_id), "demoted individual leaves the active registry")
	check(animals.active_count(&"deer") == active_before - 1 and animals.background_total(&"deer") == background_mid + 1,
		"demotion moves the animal into the background population")
	check(animals.total_population(&"deer") == total_before, "demotion preserves the total population")
	check(not animals.demote(demote_id), "demotion cannot run twice for the same individual")
	var cow_id := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	check(not animals.demote(cow_id), "domestic animals are not demoted to the wild")
	var pregnant: AnimalData = animals.get_animal(promoted[1])
	pregnant.pregnancy_seasons_left = 1
	check(not animals.demote(promoted[1]), "pregnant animals are not demoted")
	pregnant.pregnancy_seasons_left = 0
	check(animals.demote(promoted[1]), "non-pregnant adult can be demoted")
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 4. domestication, products, threats

func test_domestication_products_and_threats() -> void:
	var world := make_world(5)
	var society: PopulationManager = world["society"]
	var animals: AnimalManager = world["animals"]
	var wild_cow := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2(30, 30))
	var tame := animals.attempt_tame(wild_cow)
	check(bool(tame["ok"]) and tame["state"] == AnimalData.DOMESTICATION_HABITUATED, "first taming step habituates")
	animals.attempt_tame(wild_cow)
	var tamed := animals.attempt_tame(wild_cow)
	check(tamed["state"] == AnimalData.DOMESTICATION_TAMED, "taming threshold turns the animal TAMED")
	check(animals.domesticate(wild_cow, 1), "tamed animal can be domesticated")
	var cow: AnimalData = animals.get_animal(wild_cow)
	check(cow.domestication_state == AnimalData.DOMESTICATION_DOMESTICATED and cow.owner_id == 1,
		"domesticated animal has an owner")
	check(cow.animal_id == wild_cow and cow.alive, "domestication preserves individual identity")
	var deer_id := animals.spawn_animal(&"deer", AnimalData.MALE, 3.0)
	check(not bool(animals.attempt_tame(deer_id)["ok"]), "non-domesticatable species cannot be tamed")
	check(not animals.domesticate(deer_id, 1), "wild untamed deer cannot be domesticated")
	# Husbandry products
	var cow_female := animals.spawn_animal(&"cow", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	var cow_male := animals.spawn_animal(&"cow", AnimalData.MALE, 3.0, Vector2.ZERO, 1)
	var sheep_female := animals.spawn_animal(&"sheep", AnimalData.FEMALE, 3.0, Vector2.ZERO, 1)
	var chicken_female := animals.spawn_animal(&"chicken", AnimalData.FEMALE, 2.0, Vector2.ZERO, 1)
	var calf_female := animals.spawn_animal(&"cow", AnimalData.FEMALE, 0.5, Vector2.ZERO, 1)
	check(cow_male > 0 and calf_female > 0, "test herd created")
	var household: HouseholdData = society.households[1]
	var food_before := float(household.stock.get("food", 0.0))
	var summary: Dictionary = {}
	animals.process_season("SPRING", 1, summary)
	# food: domesticated cow 6 + cow 6 + sheep 2 + chicken 2 = 16; male and calf give nothing; wool 2 recorded.
	# Feeding (S9): three adult cows x2 + sheep 1 + chicken 0.5 = 7.5 food eaten from the household stock.
	check(absf(float(household.stock.get("food", 0.0)) - (food_before + 16.0 - 7.5)) < 0.001,
		"adult domestic females add 16 food and the adult herd eats 7.5 feed (%.1f)" % (float(household.stock.get("food", 0.0)) - food_before))
	var products: Dictionary = summary.get("animal_products", {})
	check(absf(float(products.get("food", 0.0)) - 16.0) < 0.001 and absf(float(products.get("wool", 0.0)) - 2.0) < 0.001,
		"season summary records food and wool products")
	check(absf(float(summary.get("animal_feed", {}).get("food", 0.0)) - 7.5) < 0.001,
		"season summary records the feed eaten by the domestic herd")
	var wool_found := false
	for entry in animals.season_products:
		if str(entry.get("good", "")) == "wool" and int(entry.get("animal_id", -1)) == sheep_female:
			wool_found = true
	check(wool_found, "wool production is logged against the sheep")
	check(cow_female > 0 and chicken_female > 0, "herd ids exist")
	# Threats: wolves eventually raise a threat event
	var threats_seen := [0]
	animals.threat_raised.connect(func(_threat: Dictionary) -> void: threats_seen[0] += 1)
	animals.spawn_animal(&"wolf", AnimalData.MALE, 4.0)
	animals.spawn_animal(&"wolf", AnimalData.FEMALE, 4.0)
	run_seasons(animals, 30, 1, 1)
	check(animals.threats.size() > 0 and threats_seen[0] > 0, "wolves raise threat events over time (%d)" % animals.threats.size())
	var threat: Dictionary = animals.threats[0]
	check(str(threat.get("species_id", "")) == "wolf" and str(threat.get("kind", "")) == "predator",
		"threat event references the hostile species")
	free_world(world)
	await process_frame


func _init() -> void:
	await test_species_identity_and_hunting()
	await test_reproduction_and_mortality()
	await test_background_and_promotion()
	await test_domestication_products_and_threats()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
