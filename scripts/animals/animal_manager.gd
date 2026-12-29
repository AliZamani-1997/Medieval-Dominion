class_name AnimalManager
extends Node
## Animal System manager (docs/rules/Medieval_Dominion_Animal_System.md).
## Owns species-driven individual animals (active near the village), background
## populations of the distant wilds (promotion/demotion keeps totals), hunting yields,
## domestication and husbandry products, threats, and save/load.

signal animals_changed
signal threat_raised(threat: Dictionary)

const SPECIES_DIR := "res://resources/animals/"
const SEASONS: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const MAX_ACTIVE_WILD := 24
const MAX_ACTIVE_DOMESTIC := 20

## Starting active wild animals around the village (habitat edge) and distant populations.
const STARTING_WILD: Dictionary = {
	&"deer": {"active": [Vector2(-30, 30), Vector2(30, 30), Vector2(-34, -24), Vector2(36, -26)],
		"background": 16},
	&"boar": {"active": [Vector2(-26, 34), Vector2(34, 26), Vector2(30, -30)], "background": 8},
	&"rabbit": {"active": [Vector2(-20, 34), Vector2(-16, 36), Vector2(22, 32), Vector2(26, 34),
		Vector2(10, 38)], "background": 26},
	&"wolf": {"active": [Vector2(-38, 26), Vector2(40, 22)], "background": 4},
}

var society: PopulationManager = null
var rng := RandomNumberGenerator.new()
var species: Dictionary = {}       # StringName -> AnimalSpeciesDefinition
var animals: Dictionary = {}       # int animal_id -> AnimalData (active individuals, alive or dead)
var background: Dictionary = {}    # StringName -> {males, females, juveniles, last_processed_season}
var next_animal_id: int = 1
var next_group_id: int = 1
var season_products: Array[Dictionary] = []
var hunting_log: Array[Dictionary] = []
var threats: Array[Dictionary] = []
var last_processed_season: String = ""


func setup(society_ref: PopulationManager, seed_value: int = 1, with_starting_population: bool = true) -> void:
	society = society_ref
	rng.seed = seed_value
	_load_species()
	_reset_state()
	if with_starting_population:
		_seed_starting_population()
	animals_changed.emit()


func _load_species() -> void:
	species.clear()
	var files := DirAccess.get_files_at(SPECIES_DIR)
	if files == null:
		return
	var names: Array[String] = []
	for file_name in files:
		if file_name.ends_with(".tres"):
			names.append(file_name)
	names.sort()
	for file_name in names:
		var res := load(SPECIES_DIR + file_name)
		if res is AnimalSpeciesDefinition:
			species[res.species_id] = res


func _reset_state() -> void:
	animals.clear()
	background.clear()
	season_products.clear()
	hunting_log.clear()
	threats.clear()
	next_animal_id = 1
	next_group_id = 1
	last_processed_season = ""


func _seed_starting_population() -> void:
	for species_id in STARTING_WILD:
		if not species.has(species_id):
			continue
		var entry: Dictionary = STARTING_WILD[species_id]
		var positions: Array = entry["active"]
		for index in positions.size():
			var sex := AnimalData.MALE if index % 2 == 0 else AnimalData.FEMALE
			spawn_animal(species_id, sex, -1.0, positions[index])
		var total := int(entry["background"])
		background[species_id] = {"males": total / 2, "females": total - total / 2,
			"juveniles": 0, "last_processed_season": "", "credit": 0.0}
	# A small domestic herd for the first household (milk, eggs, wool).
	if society != null and society.households.has(1):
		if species.has(&"cow"):
			spawn_animal(&"cow", AnimalData.FEMALE, -1.0, Vector2(-9.0, 2.0), 1)
		if species.has(&"sheep"):
			spawn_animal(&"sheep", AnimalData.FEMALE, -1.0, Vector2(-6.0, 0.0), 1)
			spawn_animal(&"sheep", AnimalData.FEMALE, -1.0, Vector2(-4.0, 0.5), 1)
		if species.has(&"chicken"):
			for index in 3:
				spawn_animal(&"chicken", AnimalData.FEMALE, -1.0,
					Vector2(-10.0 + index * 0.7, 3.5), 1)


# ------------------------------------------------------------------ identity and queries

func spawn_animal(species_id: StringName, sex: int = -1, age_seasons: float = -1.0,
		position: Vector2 = Vector2.ZERO, owner_id: int = -1, parents: Array[int] = [],
		region_id: StringName = &"village_wilds") -> int:
	## Creates one individual animal with a new unique id (Animal System invariant 1).
	var definition: AnimalSpeciesDefinition = species.get(species_id)
	if definition == null:
		return -1
	var animal := AnimalData.new()
	animal.animal_id = next_animal_id
	next_animal_id += 1
	animal.species_id = species_id
	animal.sex = sex if sex >= 0 else rng.randi_range(0, 1)
	animal.age_seasons = age_seasons if age_seasons >= 0.0 \
		else definition.mature_age_seasons + rng.randf_range(0.0, 4.0)
	animal.birth_season = -animal.age_seasons
	animal.health = clampf(definition.base_health * rng.randf_range(0.88, 1.0), 1.0, definition.base_health)
	animal.strength = clampf(definition.base_strength * rng.randf_range(0.85, 1.15), 1.0, 100.0)
	animal.speed = clampf(definition.base_speed * rng.randf_range(0.85, 1.15), 1.0, 100.0)
	animal.defense = clampf(definition.base_defense * rng.randf_range(0.85, 1.15), 1.0, 100.0)
	animal.condition = 1.0
	animal.hunger = 0.0
	animal.owner_id = owner_id
	animal.domestication_state = AnimalData.DOMESTICATION_DOMESTICATED if owner_id >= 0 \
		else AnimalData.DOMESTICATION_WILD
	animal.parent_ids = parents.duplicate()
	animal.region_id = region_id
	animal.position = position
	animal.wander_target = position
	animal.behavior_state = AnimalData.STATE_WANDERING if owner_id < 0 else AnimalData.STATE_IDLE
	if definition.social_structure != &"solitary" and owner_id < 0:
		animal.group_id = next_group_id
		next_group_id += 1
	animals[animal.animal_id] = animal
	animals_changed.emit()
	return animal.animal_id


func get_animal(animal_id: int) -> AnimalData:
	return animals.get(animal_id)


func active_animals(alive_only: bool = true) -> Array[AnimalData]:
	var result: Array[AnimalData] = []
	for animal: AnimalData in animals.values():
		if alive_only and not animal.alive:
			continue
		result.append(animal)
	result.sort_custom(func(a: AnimalData, b: AnimalData) -> bool: return a.animal_id < b.animal_id)
	return result


func active_count(species_id: StringName = &"") -> int:
	var count := 0
	for animal: AnimalData in animals.values():
		if not animal.alive:
			continue
		if species_id == &"" or animal.species_id == species_id:
			count += 1
	return count


func background_total(species_id: StringName = &"") -> int:
	if species_id != &"":
		var record: Dictionary = background.get(species_id, {})
		return int(record.get("males", 0)) + int(record.get("females", 0)) + int(record.get("juveniles", 0))
	var total := 0
	for record in background.values():
		total += int(record.get("males", 0)) + int(record.get("females", 0)) + int(record.get("juveniles", 0))
	return total


func total_population(species_id: StringName = &"") -> int:
	return active_count(species_id) + background_total(species_id)


# ------------------------------------------------------------------ promotion / demotion

func promote(species_id: StringName, count: int = 1) -> Array[int]:
	## Converts background population into individual active animals (no duplication).
	var created: Array[int] = []
	var record: Dictionary = background.get(species_id)
	var definition: AnimalSpeciesDefinition = species.get(species_id)
	if record == null or definition == null or count <= 0:
		return created
	for _i in count:
		if active_count(species_id) >= MAX_ACTIVE_WILD:
			break
		var sex := -1
		var age := -1.0
		if int(record.get("juveniles", 0)) > 0 and rng.randf() < 0.35:
			record["juveniles"] = int(record["juveniles"]) - 1
			age = rng.randf_range(0.0, definition.mature_age_seasons * 0.6)
			sex = rng.randi_range(0, 1)
		elif int(record.get("males", 0)) + int(record.get("females", 0)) > 0:
			var take_male := int(record.get("males", 0)) > 0 and (int(record.get("females", 0)) <= 0 or rng.randf() < 0.5)
			sex = AnimalData.MALE if take_male else AnimalData.FEMALE
			var key := "males" if take_male else "females"
			record[key] = int(record[key]) - 1
		else:
			break
		var angle := rng.randf_range(0.0, TAU)
		var spot := Vector2(cos(angle), sin(angle)) * rng.randf_range(26.0, 40.0) + Vector2(0.0, 6.0)
		var animal_id := spawn_animal(species_id, sex, age, spot)
		if animal_id >= 0:
			created.append(animal_id)
	return created


func demote(animal_id: int) -> bool:
	## Aggregates one distant wild individual back into its background population.
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or not animal.alive or animal.simulation_level != AnimalData.LEVEL_ACTIVE:
		return false
	if not animal.is_wild() or animal.pregnancy_seasons_left > 0:
		return false
	var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
	if definition == null:
		return false
	var record: Dictionary = background.get(animal.species_id)
	if record == null:
		record = {"males": 0, "females": 0, "juveniles": 0, "last_processed_season": "", "credit": 0.0}
		background[animal.species_id] = record
	if not animal.is_adult(definition):
		record["juveniles"] = int(record.get("juveniles", 0)) + 1
	elif animal.is_female():
		record["females"] = int(record.get("females", 0)) + 1
	else:
		record["males"] = int(record.get("males", 0)) + 1
	animals.erase(animal_id)
	animals_changed.emit()
	return true


# ------------------------------------------------------------------ hunting and domestication

func hunt(animal_id: int, household_id: int = -1) -> Dictionary:
	## Processes one hunted animal exactly once and records its yields.
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or not animal.alive:
		return {"ok": false, "reason": "not_alive", "meat": 0, "hide": 0}
	if not animal.is_wild():
		return {"ok": false, "reason": "domestic", "meat": 0, "hide": 0}
	var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
	if definition == null:
		return {"ok": false, "reason": "unknown_species", "meat": 0, "hide": 0}
	var stage := animal.life_stage(definition)
	var age_factor := 1.0
	if stage == AnimalData.STAGE_JUVENILE:
		age_factor = 0.4
	elif stage == AnimalData.STAGE_ADOLESCENT:
		age_factor = 0.7
	var meat := roundi(definition.hunt_meat * animal.condition * age_factor)
	var hide := roundi(definition.hunt_hide * animal.condition * age_factor)
	animal.alive = false
	animal.behavior_state = AnimalData.STATE_DEAD
	animal.pregnancy_seasons_left = 0
	if meat > 0 and household_id >= 0 and society != null and society.households.has(household_id):
		var household: HouseholdData = society.households[household_id]
		household.stock["food"] = float(household.stock.get("food", 0.0)) + float(meat)
	hunting_log.append({
		"season": last_processed_season, "animal_id": animal_id,
		"species_id": String(animal.species_id), "household_id": household_id,
		"meat": meat, "hide": hide,
	})
	animals_changed.emit()
	return {"ok": true, "reason": "", "meat": meat, "hide": hide}


func attempt_tame(animal_id: int) -> Dictionary:
	## Increments habituation of a domesticatable wild animal; reaches TAMED at the threshold.
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or not animal.alive or not animal.is_wild():
		return {"ok": false, "reason": "not_tameable", "state": &"", "habituation": 0}
	var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
	if definition == null or not definition.domesticatable:
		return {"ok": false, "reason": "not_domesticatable", "state": &"", "habituation": 0}
	animal.habituation += 1
	if animal.habituation >= definition.domestication_threshold:
		animal.domestication_state = AnimalData.DOMESTICATION_TAMED
	elif animal.domestication_state == AnimalData.DOMESTICATION_WILD:
		animal.domestication_state = AnimalData.DOMESTICATION_HABITUATED
	animals_changed.emit()
	return {"ok": true, "reason": "", "state": animal.domestication_state, "habituation": animal.habituation}


func domesticate(animal_id: int, owner_id: int) -> bool:
	## Turns a tamed wild animal into an owned domestic animal; identity is preserved.
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or not animal.alive or owner_id < 0:
		return false
	if animal.domestication_state != AnimalData.DOMESTICATION_TAMED \
			and animal.domestication_state != AnimalData.DOMESTICATION_HABITUATED:
		return false
	var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
	if definition == null or not definition.domesticatable:
		return false
	animal.domestication_state = AnimalData.DOMESTICATION_DOMESTICATED
	animal.owner_id = owner_id
	animal.region_id = &"village"
	animal.position = Vector2(-8.0, 2.0) + Vector2(animal_id % 5, (animal_id / 5) % 3) * 0.9
	animal.wander_target = animal.position
	animals_changed.emit()
	return true


# ------------------------------------------------------------------ season simulation

func process_season(season_name: String, year: int, summary) -> void:
	## One season of animal life: aging, condition, mortality, breeding, products,
	## background populations and threat rolls. Guarded against double application.
	if species.is_empty():
		return
	var label := "%d %s" % [year, season_name]
	if label == last_processed_season:
		return
	last_processed_season = label
	var season_index := float((year - 1) * 4 + maxi(SEASONS.find(season_name), 0))
	var births := 0
	var deaths := 0
	var products_total: Dictionary = {}
	var product_log: Array[Dictionary] = []

	# 1. Active individuals: aging, condition, mortality, products.
	for animal: AnimalData in animals.values():
		if not animal.alive:
			continue
		var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
		if definition == null:
			continue
		animal.age_seasons += 1.0
		if animal.is_wild():
			animal.hunger = clampf(animal.hunger + 15.0, 0.0, 100.0)
		else:
			animal.hunger = maxf(0.0, animal.hunger - 20.0)
		var target_condition := clampf(1.0 - animal.hunger / 200.0, 0.35, 1.0)
		animal.condition = move_toward(animal.condition, target_condition, 0.15)
		if animal.condition > 0.5:
			animal.health = minf(definition.base_health, animal.health + 5.0)
		else:
			animal.health = maxf(0.0, animal.health - 10.0)
		# Natural mortality (aging and weakness).
		var death_chance := 0.0
		if animal.age_seasons >= definition.lifespan_seasons:
			death_chance = 0.6
		elif animal.age_seasons >= definition.senior_age_seasons:
			death_chance = (animal.age_seasons - definition.senior_age_seasons + 1.0) * 0.06
		if animal.condition < 0.3 or animal.health <= 0.0:
			death_chance = maxf(death_chance, 0.15)
		if rng.randf() < death_chance:
			animal.alive = false
			animal.behavior_state = AnimalData.STATE_DEAD
			animal.pregnancy_seasons_left = 0
			deaths += 1
			continue
		# Domestic products for adult females in good condition.
		if animal.domestication_state == AnimalData.DOMESTICATION_DOMESTICATED \
				and animal.is_female() and animal.is_adult(definition) and animal.condition >= 0.4:
			for good in definition.products:
				var amount := float(definition.products[good]) * animal.condition
				if amount <= 0.0:
					continue
				var good_name := str(good)
				products_total[good_name] = float(products_total.get(good_name, 0.0)) + amount
				product_log.append({"season": label, "animal_id": animal.animal_id,
					"owner_id": animal.owner_id, "good": good_name, "amount": amount})
				if good_name == "food" and society != null and society.households.has(animal.owner_id):
					var household: HouseholdData = society.households[animal.owner_id]
					household.stock["food"] = float(household.stock.get("food", 0.0)) + amount

	# 2. Breeding: eligible pairs conceive during their breeding season.
	var just_bred: Dictionary = {}
	for animal: AnimalData in animals.values():
		if not animal.alive or not animal.is_female() or animal.pregnancy_seasons_left > 0:
			continue
		var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
		if definition == null or not animal.is_adult(definition):
			continue
		if not definition.breeds_in(season_name):
			continue
		if animal.last_birth_season > season_index - float(definition.recovery_seasons):
			continue
		if animal.condition < 0.5 or animal.health < definition.base_health * 0.4:
			continue
		if total_population(animal.species_id) >= definition.habitat_capacity:
			continue
		var sire := _find_eligible_male(animal, definition)
		if sire == null:
			continue
		animal.pregnancy_seasons_left = maxi(1, definition.gestation_seasons)
		animal.sire_id = sire.animal_id
		just_bred[animal.animal_id] = true

	# 3. Gestation: births create exactly one record per offspring.
	for animal: AnimalData in animals.values().duplicate():
		if not animal.alive or animal.pregnancy_seasons_left <= 0:
			continue
		if just_bred.has(animal.animal_id):
			continue    # conceived this season: the pregnancy starts counting next season
		var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
		if definition == null:
			continue
		animal.pregnancy_seasons_left -= 1
		if animal.pregnancy_seasons_left > 0:
			continue
		var room := definition.habitat_capacity - total_population(animal.species_id)
		var litter := mini(rng.randi_range(definition.litter_min, definition.litter_max), maxi(room, 0))
		if animal.domestication_state == AnimalData.DOMESTICATION_DOMESTICATED:
			litter = mini(litter, maxi(MAX_ACTIVE_DOMESTIC - _domestic_count(), 0))
		var parents: Array[int] = [animal.sire_id, animal.animal_id]
		for index in litter:
			var offset := Vector2(cos(index * 2.1), sin(index * 2.1)) * 1.2
			var calf_id := spawn_animal(animal.species_id, rng.randi_range(0, 1), 0.0,
				animal.position + offset, animal.owner_id, parents, animal.region_id)
			if calf_id >= 0:
				births += 1
		animal.last_birth_season = season_index
		animal.pregnancy_seasons_left = 0
		animal.sire_id = -1

	season_products.append_array(product_log)

	# 4. Background populations of the distant wilds.
	var wild_summary: Dictionary = {}
	for species_id in background:
		var record: Dictionary = background[species_id]
		var definition: AnimalSpeciesDefinition = species.get(species_id)
		if definition == null:
			continue
		var total := int(record.get("males", 0)) + int(record.get("females", 0)) + int(record.get("juveniles", 0))
		if total <= 0:
			wild_summary[String(species_id)] = 0
			continue
		var capacity := maxi(definition.habitat_capacity, 1)
		var females := int(record.get("females", 0))
		var credit := float(record.get("credit", 0.0))
		if total < capacity and definition.breeds_in(season_name):
			credit += float(females) * definition.background_growth * (1.0 - float(total) / float(capacity))
		var births_bg := int(floor(credit))
		credit -= float(births_bg)
		record["credit"] = credit
		var winter_factor := 1.5 if season_name == "WINTER" else 1.0
		var deaths_bg := roundi(float(total) * definition.background_mortality * winter_factor)
		deaths_bg = clampi(deaths_bg, 0, total)
		record["juveniles"] = int(record.get("juveniles", 0)) + births_bg
		var left := deaths_bg
		for key in ["juveniles", "males", "females"]:
			var take := mini(left, int(record.get(key, 0)))
			record[key] = int(record.get(key, 0)) - take
			left -= take
		var after := int(record.get("males", 0)) + int(record.get("females", 0)) + int(record.get("juveniles", 0))
		var floor_count := mini(definition.background_min, capacity)
		if after < floor_count:
			record["females"] = int(record.get("females", 0)) + (floor_count - after)
			after = floor_count
		record["last_processed_season"] = label
		wild_summary[String(species_id)] = after

	# 5. Threat rolls for hostile species (wolves, aggressive boars).
	for species_id in species:
		var definition: AnimalSpeciesDefinition = species[species_id]
		if not definition.can_attack_workers or definition.threat_chance_per_season <= 0.0:
			continue
		var adults := 0
		for animal: AnimalData in animals.values():
			if animal.alive and animal.species_id == species_id and animal.is_adult(definition) and animal.is_wild():
				adults += 1
		if adults <= 0:
			continue
		var chance := definition.threat_chance_per_season * (1.4 if season_name == "WINTER" else 1.0)
		if rng.randf() < chance:
			var threat := {
				"species_id": species_id, "kind": "predator", "severity": "moderate",
				"season": label, "adults": adults,
				"description": "%s prowl near the village" % definition.display_name,
			}
			threats.append(threat)
			threat_raised.emit(threat)

	if summary != null:
		summary["animal_births"] = int(summary.get("animal_births", 0)) + births
		summary["animal_deaths"] = int(summary.get("animal_deaths", 0)) + deaths
		summary["animal_products"] = products_total
		summary["wild_populations"] = wild_summary
		summary["animals_active"] = active_count()
		summary["animals_total"] = total_population()
	animals_changed.emit()


func _find_eligible_male(female: AnimalData, definition: AnimalSpeciesDefinition) -> AnimalData:
	for animal: AnimalData in animals.values():
		if animal == female or not animal.alive or animal.is_female():
			continue
		if animal.species_id != female.species_id:
			continue
		if animal.is_wild() != female.is_wild():
			continue
		if animal.owner_id != female.owner_id:
			continue
		if animal.is_adult(definition) and animal.condition >= 0.4 and animal.health > definition.base_health * 0.4:
			return animal
	return null


func _domestic_count() -> int:
	var count := 0
	for animal: AnimalData in animals.values():
		if animal.alive and not animal.is_wild():
			count += 1
	return count


func update_animals(delta: float) -> void:
	## Light visual wandering for active wild animals (no simulation effect).
	if delta <= 0.0:
		return
	for animal: AnimalData in animals.values():
		if not animal.alive or animal.simulation_level != AnimalData.LEVEL_ACTIVE:
			continue
		var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
		if definition == null:
			continue
		if animal.position.distance_to(animal.wander_target) < 0.6:
			var angle := rng.randf_range(0.0, TAU)
			if animal.is_wild():
				animal.wander_target = Vector2(cos(angle), sin(angle)) * rng.randf_range(24.0, 40.0) \
					+ Vector2(0.0, 6.0)
				animal.behavior_state = AnimalData.STATE_WANDERING
			else:
				animal.wander_target = animal.position \
					+ Vector2(cos(angle), sin(angle)) * rng.randf_range(0.5, 1.5)
				animal.behavior_state = AnimalData.STATE_IDLE
		else:
			var direction := (animal.wander_target - animal.position).normalized()
			var speed := definition.base_speed / 100.0 * 1.6
			animal.position += direction * speed * delta


# ------------------------------------------------------------------ save / load

func to_dict() -> Dictionary:
	var animal_list: Array = []
	for animal: AnimalData in animals.values():
		animal_list.append(animal.to_dict())
	var background_map: Dictionary = {}
	for species_id in background:
		var record: Dictionary = background[species_id]
		background_map[String(species_id)] = {
			"males": int(record.get("males", 0)), "females": int(record.get("females", 0)),
			"juveniles": int(record.get("juveniles", 0)),
			"last_processed_season": str(record.get("last_processed_season", "")),
			"credit": float(record.get("credit", 0.0)),
		}
	return {
		"animals": animal_list,
		"background": background_map,
		"next_animal_id": next_animal_id,
		"next_group_id": next_group_id,
		"season_products": season_products.duplicate(true),
		"hunting_log": hunting_log.duplicate(true),
		"threats": threats.duplicate(true),
		"last_processed_season": last_processed_season,
		"rng_state": str(rng.state),
	}


func from_dict(data: Dictionary) -> void:
	_reset_state()
	for raw in data.get("animals", []):
		var animal := AnimalData.from_dict(raw)
		animals[animal.animal_id] = animal
	for species_key in data.get("background", {}):
		var record: Dictionary = data["background"][species_key]
		background[StringName(str(species_key))] = {
			"males": int(record.get("males", 0)), "females": int(record.get("females", 0)),
			"juveniles": int(record.get("juveniles", 0)),
			"last_processed_season": str(record.get("last_processed_season", "")),
			"credit": float(record.get("credit", 0.0)),
		}
	next_animal_id = int(data.get("next_animal_id", 1))
	next_group_id = int(data.get("next_group_id", 1))
	for entry in data.get("season_products", []):
		season_products.append(entry.duplicate(true))
	for entry in data.get("hunting_log", []):
		hunting_log.append(entry.duplicate(true))
	for entry in data.get("threats", []):
		threats.append(entry.duplicate(true))
	last_processed_season = str(data.get("last_processed_season", ""))
	var saved_state := int(str(data.get("rng_state", "0")))
	if saved_state != 0:
		rng.state = saved_state
	animals_changed.emit()
