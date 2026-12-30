class_name AnimalManager
extends Node
## Animal System manager (docs/rules/Medieval_Dominion_Animal_System.md).
## Owns species-driven individual animals (active near the village), background
## populations of the distant wilds (promotion/demotion keeps totals), herds/packs,
## behavior states, hunting yields, domestication, husbandry (feeding, controlled
## breeding, products, work), threats to livestock and workers, invariants and save/load.

signal animals_changed
signal threat_raised(threat: Dictionary)
signal animal_state_changed(animal_id: int, old_state: StringName, new_state: StringName)
signal animal_born(animal_id: int, parent_ids: Array)
signal animal_died(animal_id: int, cause: String)
signal animal_domesticated(animal_id: int, owner_id: int)
signal animal_hunted(animal_id: int, household_id: int)
signal animal_owner_changed(animal_id: int, old_owner_id: int, new_owner_id: int)
signal animal_group_changed(animal_id: int, group_id: int)

const SPECIES_DIR := "res://resources/animals/"
const SEASONS: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const MAX_ACTIVE_WILD := 24
const MAX_ACTIVE_DOMESTIC := 20
const SCHEMA_VERSION := 1

## Herds/packs (Animal System §10.3): social wild species join a group of the same species.
const GROUP_COHESION_RADIUS := 3.0
const GROUP_SPREAD := 2.2
## Behavior decisions run on a scheduled interval, never every frame (§10.2, §16.4).
const DECISION_INTERVAL := 1.0
## Threat states persist until the next season boundary.
const THREAT_STATES: Array[StringName] = [&"FLEEING", &"DEFENDING", &"ATTACKING"]

## Husbandry (Animal System §13-14).
const PEN_BASE_CAPACITY := 8
const PEN_PER_HOUSE_LEVEL := 2
const TAME_MIN_CONDITION := 0.4
const TAME_MIN_HEALTH_FRACTION := 0.4
const FEED_HUNGER_RECOVERY := 20.0
const FEED_HUNGER_INCREASE := 15.0
const WORK_CONDITION_MIN := 0.5
const WORK_HEALTH_FRACTION := 0.6
const HUNT_AGE_FACTORS: Dictionary = {
	&"JUVENILE": 0.4, &"ADOLESCENT": 0.7, &"ADULT": 1.0, &"SENIOR": 1.0,
}

## Predation pressure on background prey when adult carnivores are active (§23 Phase 3).
const PREDATION_PRESSURE := 1.15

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
## Visual wandering uses its own stream so movement never perturbs simulation rolls.
var wander_rng := RandomNumberGenerator.new()
var species: Dictionary = {}       # StringName -> AnimalSpeciesDefinition
var animals: Dictionary = {}       # int animal_id -> AnimalData (active individuals, alive or dead)
var groups: Dictionary = {}        # int group_id -> {id, species_id, member_ids, leader_id, state, target}
var background: Dictionary = {}    # StringName -> {males, females, juveniles, last_processed_season, credit}
var next_animal_id: int = 1
var next_group_id: int = 1
var season_products: Array[Dictionary] = []
var hunting_log: Array[Dictionary] = []
var threats: Array[Dictionary] = []
var ownership_transfers: Array[Dictionary] = []
var feed_records: Array[Dictionary] = []
var last_processed_season: String = ""
var current_season: String = "SPRING"
## Number of scheduled behavior decision ticks so far (performance evidence, §24).
var decision_updates: int = 0
var _decision_clock: float = 0.0


func setup(society_ref: PopulationManager, seed_value: int = 1, with_starting_population: bool = true) -> void:
	society = society_ref
	rng.seed = seed_value
	wander_rng.seed = seed_value + 7919
	_load_species()
	_reset_state()
	if with_starting_population:
		_seed_starting_population()
	_rebuild_groups()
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
	groups.clear()
	background.clear()
	season_products.clear()
	hunting_log.clear()
	threats.clear()
	ownership_transfers.clear()
	feed_records.clear()
	next_animal_id = 1
	next_group_id = 1
	last_processed_season = ""
	current_season = "SPRING"
	decision_updates = 0
	_decision_clock = 0.0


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
	animals[animal.animal_id] = animal
	if owner_id < 0:
		_join_group(animal)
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


# ------------------------------------------------------------------ herds and packs (§10.3)

func _join_group(animal: AnimalData) -> void:
	## Wild social animals join a group of their species with room, or found a new one.
	if animal.owner_id >= 0:
		return
	var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
	if definition == null or definition.social_structure == &"solitary":
		return
	var target_group := -1
	var group_ids: Array = groups.keys()
	group_ids.sort()
	for group_id in group_ids:
		var group: Dictionary = groups[group_id]
		if group["species_id"] == animal.species_id and group["member_ids"].size() < definition.group_size:
			target_group = int(group_id)
			break
	if target_group < 0:
		target_group = next_group_id
		next_group_id += 1
		groups[target_group] = {"id": target_group, "species_id": animal.species_id,
			"member_ids": [], "leader_id": -1, "state": AnimalData.STATE_WANDERING,
			"target": animal.position}
	var chosen: Dictionary = groups[target_group]
	chosen["member_ids"].append(animal.animal_id)
	if int(chosen["leader_id"]) < 0:
		chosen["leader_id"] = animal.animal_id
	animal.group_id = target_group
	animal_group_changed.emit(animal.animal_id, target_group)


func _leave_group(animal: AnimalData) -> void:
	if animal.group_id < 0 or not groups.has(animal.group_id):
		animal.group_id = -1
		return
	var group: Dictionary = groups[animal.group_id]
	group["member_ids"].erase(animal.animal_id)
	if group["member_ids"].is_empty():
		groups.erase(animal.group_id)
	else:
		if int(group["leader_id"]) == animal.animal_id:
			var next_leader := int(group["member_ids"][0])
			for member_id in group["member_ids"]:
				if int(member_id) < next_leader:
					next_leader = int(member_id)
			group["leader_id"] = next_leader
	animal.group_id = -1
	animal_group_changed.emit(animal.animal_id, -1)


func _rebuild_groups() -> void:
	## Rebuilds groups from the active wild animals (old saves without a groups section).
	groups.clear()
	for animal: AnimalData in animals.values():
		animal.group_id = -1
	for animal: AnimalData in active_animals():
		if animal.is_wild():
			_join_group(animal)


func group_of(animal_id: int) -> Dictionary:
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or animal.group_id < 0:
		return {}
	return groups.get(animal.group_id, {})


func group_members(group_id: int) -> Array[AnimalData]:
	var result: Array[AnimalData] = []
	var group: Dictionary = groups.get(group_id, {})
	for member_id in group.get("member_ids", []):
		var animal: AnimalData = animals.get(int(member_id))
		if animal != null and animal.alive:
			result.append(animal)
	return result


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
	_leave_group(animal)
	animals.erase(animal_id)
	animals_changed.emit()
	return true


# ------------------------------------------------------------------ hunting and domestication

func hunting_yields(animal_id: int) -> Dictionary:
	## Data-driven yield preview (Animal System §12): species profile × body condition × age stage.
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or not animal.alive or not animal.is_wild():
		return {"ok": false, "meat": 0, "hide": 0, "age_factor": 0.0, "condition": 0.0}
	var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
	if definition == null:
		return {"ok": false, "meat": 0, "hide": 0, "age_factor": 0.0, "condition": 0.0}
	var stage := animal.life_stage(definition)
	var age_factor := float(HUNT_AGE_FACTORS.get(stage, 1.0))
	return {
		"ok": true,
		"meat": roundi(definition.hunt_meat * animal.condition * age_factor),
		"hide": roundi(definition.hunt_hide * animal.condition * age_factor),
		"age_factor": age_factor,
		"condition": animal.condition,
	}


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
	var yields := hunting_yields(animal_id)
	var meat := int(yields["meat"])
	var hide := int(yields["hide"])
	animal.alive = false
	animal.behavior_state = AnimalData.STATE_DEAD
	animal.pregnancy_seasons_left = 0
	animal.work_role = &""
	_leave_group(animal)
	if meat > 0 and household_id >= 0 and society != null and society.households.has(household_id):
		var household: HouseholdData = society.households[household_id]
		household.stock["food"] = float(household.stock.get("food", 0.0)) + float(meat)
	hunting_log.append({
		"season": last_processed_season, "animal_id": animal_id,
		"species_id": String(animal.species_id), "household_id": household_id,
		"meat": meat, "hide": hide,
	})
	animal_hunted.emit(animal_id, household_id)
	animals_changed.emit()
	return {"ok": true, "reason": "", "meat": meat, "hide": hide}


func attempt_tame(animal_id: int) -> Dictionary:
	## Increments habituation of a domesticatable wild animal; reaches TAMED at the threshold.
	## Eligibility follows Animal System §13.1: species, age, health and condition.
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or not animal.alive or not animal.is_wild():
		return {"ok": false, "reason": "not_tameable", "state": &"", "habituation": 0}
	var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
	if definition == null or not definition.domesticatable:
		return {"ok": false, "reason": "not_domesticatable", "state": &"", "habituation": 0}
	if animal.age_seasons < definition.mature_age_seasons * 0.5:
		return {"ok": false, "reason": "too_young", "state": animal.domestication_state, "habituation": animal.habituation}
	if animal.health < definition.base_health * TAME_MIN_HEALTH_FRACTION or animal.condition < TAME_MIN_CONDITION:
		return {"ok": false, "reason": "unhealthy", "state": animal.domestication_state, "habituation": animal.habituation}
	animal.habituation += 1
	if animal.habituation >= definition.domestication_threshold:
		animal.domestication_state = AnimalData.DOMESTICATION_TAMED
	elif animal.domestication_state == AnimalData.DOMESTICATION_WILD:
		animal.domestication_state = AnimalData.DOMESTICATION_HABITUATED
	animals_changed.emit()
	return {"ok": true, "reason": "", "state": animal.domestication_state, "habituation": animal.habituation}


func pen_capacity(household_id: int) -> int:
	## Domestic animal capacity of a household pen (Animal System §14.3): base + bigger houses.
	var level := 1
	if society != null and society.households.has(household_id):
		level = society.households[household_id].house_level
	return PEN_BASE_CAPACITY + PEN_PER_HOUSE_LEVEL * maxi(level - 1, 0)


func domestic_count_for(household_id: int) -> int:
	var count := 0
	for animal: AnimalData in animals.values():
		if animal.alive and animal.owner_id == household_id:
			count += 1
	return count


func domestication_refusal_reason(animal_id: int, owner_id: int) -> String:
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or not animal.alive:
		return "not_alive"
	if owner_id < 0:
		return "no_owner"
	if animal.domestication_state != AnimalData.DOMESTICATION_TAMED \
			and animal.domestication_state != AnimalData.DOMESTICATION_HABITUATED:
		return "not_tamed"
	var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
	if definition == null or not definition.domesticatable:
		return "not_domesticatable"
	if society != null and not society.households.has(owner_id):
		return "unknown_household"
	if domestic_count_for(owner_id) >= pen_capacity(owner_id):
		return "pen_full"
	return ""


func domesticate(animal_id: int, owner_id: int) -> bool:
	## Turns a tamed wild animal into an owned domestic animal; identity is preserved.
	if domestication_refusal_reason(animal_id, owner_id) != "":
		return false
	var animal: AnimalData = animals[animal_id]
	_leave_group(animal)
	animal.domestication_state = AnimalData.DOMESTICATION_DOMESTICATED
	animal.owner_id = owner_id
	animal.region_id = &"village"
	animal.position = Vector2(-8.0, 2.0) + Vector2(animal_id % 5, (animal_id / 5) % 3) * 0.9
	animal.wander_target = animal.position
	animal_owner_changed.emit(animal_id, -1, owner_id)
	animal_domesticated.emit(animal_id, owner_id)
	animals_changed.emit()
	return true


func transfer_ownership(animal_id: int, new_owner_id: int) -> bool:
	## Moves a domesticated animal to another owner as a recorded transfer; no new animal.
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or not animal.alive or animal.owner_id < 0:
		return false
	if animal.domestication_state != AnimalData.DOMESTICATION_DOMESTICATED:
		return false
	if new_owner_id < 0 or new_owner_id == animal.owner_id:
		return false
	if society != null and not society.households.has(new_owner_id):
		return false
	if domestic_count_for(new_owner_id) >= pen_capacity(new_owner_id):
		return false
	var old_owner := animal.owner_id
	animal.owner_id = new_owner_id
	if animal.custodian_person_id >= 0 and society != null:
		var caretaker: PersonData = society.persons.get(animal.custodian_person_id)
		if caretaker == null or not caretaker.alive or caretaker.household_id != new_owner_id:
			animal.custodian_person_id = -1
	ownership_transfers.append({"season": last_processed_season, "animal_id": animal_id,
		"old_owner_id": old_owner, "new_owner_id": new_owner_id})
	if ownership_transfers.size() > 200:
		ownership_transfers = ownership_transfers.slice(ownership_transfers.size() - 200)
	animal_owner_changed.emit(animal_id, old_owner, new_owner_id)
	animals_changed.emit()
	return true


func assign_caretaker(animal_id: int, person_id: int) -> bool:
	## Assigns or clears a caretaker (custody) without changing ownership (§13.2, invariant 9).
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or not animal.alive or animal.owner_id < 0:
		return false
	if person_id < 0:
		animal.custodian_person_id = -1
		animals_changed.emit()
		return true
	if society == null or not society.persons.has(person_id):
		return false
	var person: PersonData = society.persons[person_id]
	if not person.alive or person.departed or not person.is_adult() or person.household_id != animal.owner_id:
		return false
	animal.custodian_person_id = person_id
	animals_changed.emit()
	return true


func set_breeding_allowed(animal_id: int, allowed: bool) -> bool:
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or not animal.alive:
		return false
	animal.breeding_allowed = allowed
	animals_changed.emit()
	return true


# ------------------------------------------------------------------ work (§14.2)

func assign_work(animal_id: int, role: StringName) -> Dictionary:
	## Gives a fit domesticated animal a work role (e.g. a cow plows the owner's fields).
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or not animal.alive:
		return {"ok": false, "reason": "not_alive"}
	if animal.owner_id < 0 or animal.domestication_state != AnimalData.DOMESTICATION_DOMESTICATED:
		return {"ok": false, "reason": "not_domestic"}
	var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
	if definition == null or definition.work_role == &"":
		return {"ok": false, "reason": "no_work_role"}
	if role != definition.work_role:
		return {"ok": false, "reason": "wrong_role"}
	if not animal.is_adult(definition):
		return {"ok": false, "reason": "too_young"}
	if animal.condition < WORK_CONDITION_MIN or animal.health < definition.base_health * WORK_HEALTH_FRACTION:
		return {"ok": false, "reason": "unfit"}
	animal.work_role = role
	animals_changed.emit()
	return {"ok": true, "reason": ""}


func clear_work(animal_id: int) -> bool:
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or animal.work_role == &"":
		return false
	animal.work_role = &""
	animals_changed.emit()
	return true


func work_bonus(household_id: int, job_id: StringName) -> float:
	## Output bonus from the household's working animals for a job (plow -> farmer fields).
	var bonus := 0.0
	for animal: AnimalData in animals.values():
		if not animal.alive or animal.owner_id != household_id or animal.work_role == &"":
			continue
		var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
		if definition == null or definition.work_role != animal.work_role:
			continue
		if animal.work_role == &"plow" and job_id != &"farmer":
			continue
		if animal.condition < WORK_CONDITION_MIN or animal.health < definition.base_health * WORK_HEALTH_FRACTION:
			continue
		bonus += definition.work_bonus
	return bonus


# ------------------------------------------------------------------ season simulation

func process_season(season_name: String, year: int, summary) -> void:
	## One season of animal life: aging, condition, feeding, mortality, breeding, births,
	## products, background populations, predation pressure and threat rolls.
	## Guarded against double application by the season label.
	if species.is_empty():
		return
	var label := "%d %s" % [year, season_name]
	if label == last_processed_season:
		return
	last_processed_season = label
	current_season = season_name
	var season_index := float((year - 1) * 4 + maxi(SEASONS.find(season_name), 0))
	var births := 0
	var deaths := 0
	var products_total: Dictionary = {}
	var product_log: Array[Dictionary] = []
	var feed_total: Dictionary = {}

	# 1. Active individuals: aging, feeding, condition, mortality, products.
	for animal: AnimalData in animals.values():
		if not animal.alive:
			continue
		var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
		if definition == null:
			continue
		animal.age_seasons += 1.0
		# Threat states last one season; the new season starts calm.
		if THREAT_STATES.has(animal.behavior_state):
			animal_state_changed.emit(animal.animal_id, animal.behavior_state, AnimalData.STATE_WANDERING)
			animal.behavior_state = AnimalData.STATE_WANDERING if animal.is_wild() else AnimalData.STATE_IDLE
		if animal.is_wild():
			animal.hunger = clampf(animal.hunger + FEED_HUNGER_INCREASE, 0.0, 100.0)
		else:
			var fed := _feed_animal(animal, definition, label, feed_total)
			if fed:
				animal.hunger = maxf(0.0, animal.hunger - FEED_HUNGER_RECOVERY)
			else:
				animal.hunger = clampf(animal.hunger + FEED_HUNGER_INCREASE, 0.0, 100.0)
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
			animal.work_role = &""
			_leave_group(animal)
			deaths += 1
			animal_died.emit(animal.animal_id, "natural")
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

	# 2. Breeding: eligible pairs conceive during their breeding season (controlled for domestic).
	var just_bred: Dictionary = {}
	for animal: AnimalData in animals.values():
		if not animal.alive or not animal.is_female() or animal.pregnancy_seasons_left > 0:
			continue
		if not animal.breeding_allowed:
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
				animal_born.emit(calf_id, parents)
		animal.last_birth_season = season_index
		animal.pregnancy_seasons_left = 0
		animal.sire_id = -1

	season_products.append_array(product_log)
	if season_products.size() > 400:
		season_products = season_products.slice(season_products.size() - 400)
	if feed_records.size() > 200:
		feed_records = feed_records.slice(feed_records.size() - 200)

	# 4. Background populations of the distant wilds (predation pressure from active predators).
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
		var deaths_bg := roundi(float(total) * definition.background_mortality * winter_factor
			* predation_pressure(species_id))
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

	# 5. Threat rolls for hostile species (wolves and other aggressive profiles), resolved once.
	for species_id in species:
		var definition: AnimalSpeciesDefinition = species[species_id]
		if not (definition.can_attack_workers or definition.can_attack_livestock):
			continue
		if definition.threat_chance_per_season <= 0.0:
			continue
		var adults := 0
		for animal: AnimalData in animals.values():
			if animal.alive and animal.species_id == species_id and animal.is_adult(definition) and animal.is_wild():
				adults += 1
		if adults <= 0:
			continue
		var chance := definition.threat_chance_per_season * (1.4 if season_name == "WINTER" else 1.0)
		if rng.randf() < chance:
			var threat := _create_threat(definition, species_id, label, adults)
			_resolve_threat(threat, definition, summary)

	if summary != null:
		summary["animal_births"] = int(summary.get("animal_births", 0)) + births
		summary["animal_deaths"] = int(summary.get("animal_deaths", 0)) + deaths
		summary["animal_products"] = products_total
		summary["animal_feed"] = feed_total
		summary["wild_populations"] = wild_summary
		summary["animals_active"] = active_count()
		summary["animals_total"] = total_population()
	animals_changed.emit()


func _feed_animal(animal: AnimalData, definition: AnimalSpeciesDefinition, label: String,
		feed_total: Dictionary) -> bool:
	## Adult domestic animals eat feed_per_season from the owner household's food stock.
	## Returns true when fed (or when no household model is attached: grazing).
	if definition.feed_per_season <= 0.0 or not animal.is_adult(definition):
		return true
	if society == null or not society.households.has(animal.owner_id):
		return true
	var household: HouseholdData = society.households[animal.owner_id]
	var cost := definition.feed_per_season
	var stock := float(household.stock.get("food", 0.0))
	var taken := minf(stock, cost)
	if taken > 0.0:
		household.stock["food"] = stock - taken
	feed_total["food"] = float(feed_total.get("food", 0.0)) + taken
	feed_records.append({"season": label, "animal_id": animal.animal_id,
		"household_id": animal.owner_id, "good": "food", "amount": taken})
	return taken >= cost - 0.0001


func predation_pressure(species_id: StringName) -> float:
	## Background prey dies faster while adult wild carnivores are active (Phase 3).
	var definition: AnimalSpeciesDefinition = species.get(species_id)
	if definition == null or definition.category == &"carnivore":
		return 1.0
	var predators := 0
	for animal: AnimalData in animals.values():
		if not animal.alive or not animal.is_wild():
			continue
		var predator_def: AnimalSpeciesDefinition = species.get(animal.species_id)
		if predator_def != null and predator_def.category == &"carnivore" and animal.is_adult(predator_def):
			predators += 1
	if predators <= 0:
		return 1.0
	return PREDATION_PRESSURE


func _create_threat(definition: AnimalSpeciesDefinition, species_id: StringName,
		label: String, adults: int) -> Dictionary:
	var severity := "minor" if adults <= 1 else ("moderate" if adults <= 3 else "major")
	var target_kind := "village"
	var has_livestock := not _livestock_ids().is_empty()
	var has_workers := society != null and not _worker_ids().is_empty()
	if definition.can_attack_livestock and has_livestock and (not has_workers or rng.randf() < 0.6):
		target_kind = "livestock"
	elif definition.can_attack_workers and has_workers:
		target_kind = "workers"
	return {
		"species_id": species_id, "kind": "predator", "target_kind": target_kind,
		"severity": severity, "season": label, "adults": adults, "resolved": false,
		"description": "%s prowl near the village" % definition.display_name,
	}


func resolve_threat(threat: Dictionary, summary = null) -> bool:
	## Resolves an external threat event once (idempotent); returns true if it was new.
	if bool(threat.get("resolved", false)):
		return false
	var definition: AnimalSpeciesDefinition = species.get(StringName(str(threat.get("species_id", ""))))
	if definition == null:
		return false
	_resolve_threat(threat, definition, summary)
	return true


func _resolve_threat(threat: Dictionary, definition: AnimalSpeciesDefinition, summary) -> void:
	## One outcome per threat: livestock may be hurt or killed, a worker may be injured.
	## The outcome is applied once and the event is recorded with its result.
	if bool(threat.get("resolved", false)):
		return
	threat["resolved"] = true
	var target_kind := str(threat.get("target_kind", "village"))
	if target_kind == "livestock":
		var livestock := _livestock_ids()
		if not livestock.is_empty():
			var target_id: int = livestock[rng.randi() % livestock.size()]
			var target: AnimalData = animals.get(target_id)
			if target != null and target.alive:
				var damage := 12.0 + definition.aggression * 20.0 + rng.randf_range(0.0, 8.0)
				target.health = maxf(0.0, target.health - damage)
				threat["target_animal_id"] = target_id
				threat["damage"] = damage
				if target.health <= 0.0:
					target.alive = false
					target.behavior_state = AnimalData.STATE_DEAD
					target.pregnancy_seasons_left = 0
					target.work_role = &""
					_leave_group(target)
					threat["killed"] = true
					if summary != null:
						summary["animal_deaths"] = int(summary.get("animal_deaths", 0)) + 1
					animal_died.emit(target_id, "predation")
				else:
					threat["killed"] = false
					respond_to_threat(target_id, 0.8, {"defending_offspring": false})
	elif target_kind == "workers" and society != null:
		var workers := _worker_ids()
		if not workers.is_empty():
			var person_id: int = workers[rng.randi() % workers.size()]
			var person: PersonData = society.persons.get(person_id)
			if person != null and person.alive:
				var injury := roundi(4.0 + definition.aggression * 10.0 + rng.randf_range(0.0, 3.0))
				person.health = maxf(0.0, person.health - float(injury))
				threat["target_person_id"] = person_id
				threat["injury"] = injury
				if summary != null:
					summary["animal_injuries"] = int(summary.get("animal_injuries", 0)) + 1
	threats.append(threat)
	if threats.size() > 200:
		threats = threats.slice(threats.size() - 200)
	threat_raised.emit(threat)


func _livestock_ids() -> Array[int]:
	var ids: Array[int] = []
	for animal: AnimalData in animals.values():
		if animal.alive and animal.owner_id >= 0:
			ids.append(animal.animal_id)
	ids.sort()
	return ids


func _worker_ids() -> Array[int]:
	var ids: Array[int] = []
	if society == null:
		return ids
	for person: PersonData in society.persons.values():
		if person.alive and not person.departed and person.is_adult() and person.job_id != &"":
			ids.append(person.id)
	if ids.is_empty():
		for person: PersonData in society.persons.values():
			if person.alive and not person.departed and person.is_adult():
				ids.append(person.id)
	ids.sort()
	return ids


# ------------------------------------------------------------------ behavior and movement (§10)

func respond_to_threat(animal_id: int, threat_level: float, context: Dictionary = {}) -> StringName:
	## Species-profile threat response: flee, defend, attack or ignore (Animal System §11).
	var animal: AnimalData = animals.get(animal_id)
	if animal == null or not animal.alive:
		return &""
	var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
	if definition == null:
		return &""
	var old_state := animal.behavior_state
	var new_state := old_state
	var defending_offspring: bool = bool(context.get("defending_offspring", false))
	if definition.can_defend and (threat_level >= definition.defend_threshold
			or (defending_offspring and definition.can_defend)):
		if (definition.can_attack_workers or definition.can_attack_livestock) \
				and threat_level >= 0.8 and definition.aggression >= 0.7:
			new_state = AnimalData.STATE_ATTACKING
		else:
			new_state = AnimalData.STATE_DEFENDING
	elif threat_level >= definition.fear_threshold:
		new_state = AnimalData.STATE_FLEEING
	if new_state != old_state:
		animal.behavior_state = new_state
		animal_state_changed.emit(animal.animal_id, old_state, new_state)
	return new_state


func _find_eligible_male(female: AnimalData, definition: AnimalSpeciesDefinition) -> AnimalData:
	for animal: AnimalData in animals.values():
		if animal == female or not animal.alive or animal.is_female():
			continue
		if animal.species_id != female.species_id:
			continue
		if not animal.breeding_allowed:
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


func _decide_behavior(animal: AnimalData, definition: AnimalSpeciesDefinition) -> void:
	## One behavior decision for an active animal; only supported states are used (§24).
	var old_state := animal.behavior_state
	# Threat responses persist until the season boundary.
	if THREAT_STATES.has(old_state):
		return
	var new_state: StringName = old_state
	if animal.health < definition.base_health * 0.4 or animal.condition < 0.35:
		new_state = AnimalData.STATE_INJURED
	elif animal.is_wild():
		if animal.hunger >= 50.0:
			new_state = AnimalData.STATE_SEARCHING_FOOD
		elif definition.breeds_in(current_season) and animal.is_adult(definition) \
				and not (animal.is_female() and animal.pregnancy_seasons_left > 0):
			new_state = AnimalData.STATE_SEEKING_MATE
		elif definition.social_structure != &"solitary" and animal.group_id >= 0:
			new_state = AnimalData.STATE_SOCIALIZING
		else:
			new_state = AnimalData.STATE_WANDERING
	else:
		new_state = AnimalData.STATE_SEARCHING_FOOD if animal.hunger >= 50.0 else AnimalData.STATE_IDLE
	if not definition.supports_state(new_state):
		new_state = AnimalData.STATE_WANDERING if definition.supports_state(AnimalData.STATE_WANDERING) \
			else AnimalData.STATE_IDLE
	if new_state != old_state:
		animal.behavior_state = new_state
		animal_state_changed.emit(animal.animal_id, old_state, new_state)


func _decision_tick() -> void:
	## Scheduled decisions: group destinations and per-animal behavior states.
	decision_updates += 1
	var group_ids: Array = groups.keys()
	group_ids.sort()
	for group_id in group_ids:
		var group: Dictionary = groups[group_id]
		var leader: AnimalData = animals.get(int(group["leader_id"]))
		if leader == null or not leader.alive:
			continue
		var target: Vector2 = group["target"]
		if target == Vector2.ZERO or leader.position.distance_to(target) < GROUP_COHESION_RADIUS * 2.0:
			var angle := wander_rng.randf_range(0.0, TAU)
			group["target"] = Vector2(cos(angle), sin(angle)) * wander_rng.randf_range(24.0, 40.0) \
				+ Vector2(0.0, 6.0)
			group["state"] = AnimalData.STATE_WANDERING
	for animal: AnimalData in animals.values():
		if not animal.alive or animal.simulation_level != AnimalData.LEVEL_ACTIVE:
			continue
		var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
		if definition == null:
			continue
		if animal.group_id < 0 and animal.position.distance_to(animal.wander_target) < 0.6:
			var angle := wander_rng.randf_range(0.0, TAU)
			if animal.is_wild():
				animal.wander_target = Vector2(cos(angle), sin(angle)) * wander_rng.randf_range(24.0, 40.0) \
					+ Vector2(0.0, 6.0)
			else:
				animal.wander_target = animal.position \
					+ Vector2(cos(angle), sin(angle)) * wander_rng.randf_range(0.5, 1.5)
		_decide_behavior(animal, definition)


func _group_target_for(animal: AnimalData) -> Vector2:
	if animal.group_id < 0 or not groups.has(animal.group_id):
		return animal.wander_target
	var group: Dictionary = groups[animal.group_id]
	var members: Array = group["member_ids"]
	var index := members.find(animal.animal_id)
	var angle := float(animal.animal_id) * 2.399963
	var offset := Vector2(cos(angle), sin(angle)) * GROUP_SPREAD * float(maxi(index, 0))
	return group["target"] + offset


func update_animals(delta: float) -> void:
	## Visual movement for active animals (no simulation effect). Movement runs every call;
	## behavior decisions and destination picks run only on the scheduled decision interval.
	if delta <= 0.0:
		return
	_decision_clock += delta
	if _decision_clock >= DECISION_INTERVAL:
		_decision_clock = fmod(_decision_clock, DECISION_INTERVAL)
		_decision_tick()
	for animal: AnimalData in animals.values():
		if not animal.alive or animal.simulation_level != AnimalData.LEVEL_ACTIVE:
			continue
		var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
		if definition == null:
			continue
		var target := _group_target_for(animal)
		if animal.position.distance_to(target) < 0.6:
			continue
		var direction := (target - animal.position).normalized()
		var speed := definition.base_speed / 100.0 * 1.6
		if animal.behavior_state == AnimalData.STATE_FLEEING:
			speed *= 1.6
		elif animal.behavior_state == AnimalData.STATE_INJURED:
			speed *= 0.5
		animal.position += direction * speed * delta


# ------------------------------------------------------------------ invariants (§25)

func invariant_violations() -> Array[String]:
	## Checks the technical invariants of Animal System §25 and returns human-readable problems.
	var problems: Array[String] = []
	for key in animals:
		var animal: AnimalData = animals[key]
		if int(key) != animal.animal_id or animal.animal_id <= 0:
			problems.append("animal key %s does not match id %d" % [str(key), animal.animal_id])
		if animal.species_id == &"" or not species.has(animal.species_id):
			problems.append("animal %d has unknown species %s" % [animal.animal_id, str(animal.species_id)])
		if animal.alive and animal.behavior_state == AnimalData.STATE_DEAD:
			problems.append("animal %d is alive but marked DEAD" % animal.animal_id)
		if not animal.alive and animal.behavior_state != AnimalData.STATE_DEAD:
			problems.append("animal %d is dead but state is %s" % [animal.animal_id, str(animal.behavior_state)])
		if not animal.alive and animal.pregnancy_seasons_left != 0:
			problems.append("dead animal %d is still pregnant" % animal.animal_id)
		if animal.pregnancy_seasons_left > 0 and (not animal.is_female() or not animal.alive):
			problems.append("animal %d has an invalid pregnancy" % animal.animal_id)
		if animal.health < 0.0 or animal.condition < 0.0 or animal.condition > 1.0001 \
				or animal.hunger < 0.0 or animal.hunger > 100.0001 or animal.habituation < 0:
			problems.append("animal %d has out-of-range condition values" % animal.animal_id)
		var definition: AnimalSpeciesDefinition = species.get(animal.species_id)
		if definition != null and animal.alive and not definition.supports_state(animal.behavior_state):
			problems.append("animal %d uses unsupported state %s" % [animal.animal_id, str(animal.behavior_state)])
		for parent_id in animal.parent_ids:
			if int(parent_id) >= animal.animal_id:
				problems.append("animal %d has a parent born after it" % animal.animal_id)
		if animal.owner_id >= 0:
			if animal.domestication_state != AnimalData.DOMESTICATION_DOMESTICATED:
				problems.append("animal %d has an owner but is not DOMESTICATED" % animal.animal_id)
			if society != null and not society.households.has(animal.owner_id):
				problems.append("animal %d is owned by unknown household %d" % [animal.animal_id, animal.owner_id])
			if animal.work_role != &"":
				if definition == null or definition.work_role != animal.work_role:
					problems.append("animal %d has work role %s it cannot perform" % [animal.animal_id, str(animal.work_role)])
				if definition != null and not animal.is_adult(definition):
					problems.append("animal %d works while too young" % animal.animal_id)
		else:
			if animal.domestication_state == AnimalData.DOMESTICATION_DOMESTICATED:
				problems.append("animal %d is DOMESTICATED without an owner" % animal.animal_id)
			if animal.work_role != &"":
				problems.append("wild animal %d has a work role" % animal.animal_id)
		if animal.custodian_person_id >= 0:
			if animal.owner_id < 0:
				problems.append("wild animal %d has a caretaker" % animal.animal_id)
			elif society != null:
				var caretaker: PersonData = society.persons.get(animal.custodian_person_id)
				if caretaker == null or not caretaker.alive or caretaker.household_id != animal.owner_id:
					problems.append("animal %d has a caretaker outside the owner household" % animal.animal_id)
		# Group membership (invariant 5): one group, members exist, same species, alive, wild.
		if animal.group_id >= 0:
			if not groups.has(animal.group_id):
				problems.append("animal %d points at missing group %d" % [animal.animal_id, animal.group_id])
			else:
				var group: Dictionary = groups[animal.group_id]
				if not group["member_ids"].has(animal.animal_id):
					problems.append("animal %d is not listed in group %d" % [animal.animal_id, animal.group_id])
				if group["species_id"] != animal.species_id or animal.owner_id >= 0:
					problems.append("animal %d is in a group of another species or is domestic" % animal.animal_id)
	var memberships: Dictionary = {}
	for group_id in groups:
		var group: Dictionary = groups[group_id]
		if int(group.get("id", group_id)) != int(group_id):
			problems.append("group key %s does not match id" % str(group_id))
		if group["member_ids"].is_empty():
			problems.append("group %s is empty" % str(group_id))
		for member_id in group["member_ids"]:
			memberships[member_id] = int(memberships.get(member_id, 0)) + 1
			var member: AnimalData = animals.get(int(member_id))
			if member == null or not member.alive or member.group_id != int(group_id):
				problems.append("group %s has an invalid member %s" % [str(group_id), str(member_id)])
			elif member.species_id != group["species_id"]:
				problems.append("group %s mixes species" % str(group_id))
		var leader_id := int(group["leader_id"])
		if not group["member_ids"].has(leader_id):
			problems.append("group %s leader %d is not a member" % [str(group_id), leader_id])
	for member_id in memberships:
		if int(memberships[member_id]) > 1:
			problems.append("animal %d belongs to more than one group" % int(member_id))
	for species_id in background:
		var record: Dictionary = background[species_id]
		if not species.has(species_id):
			problems.append("background has unknown species %s" % str(species_id))
		for key in ["males", "females", "juveniles"]:
			if int(record.get(key, 0)) < 0:
				problems.append("background %s has negative %s" % [str(species_id), key])
	var hunted: Dictionary = {}
	for entry in hunting_log:
		var hunted_id := int(entry.get("animal_id", -1))
		if hunted.has(hunted_id):
			problems.append("animal %d is hunted more than once" % hunted_id)
		hunted[hunted_id] = true
		var animal: AnimalData = animals.get(hunted_id)
		if animal != null and animal.alive:
			problems.append("hunted animal %d is still alive" % hunted_id)
	for animal: AnimalData in animals.values():
		if animal.alive and animal.simulation_level != AnimalData.LEVEL_ACTIVE \
				and animal.simulation_level != AnimalData.LEVEL_BACKGROUND:
			problems.append("animal %d has unknown simulation level" % animal.animal_id)
	return problems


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
	var group_map: Dictionary = {}
	for group_id in groups:
		var group: Dictionary = groups[group_id]
		var target: Vector2 = group["target"]
		group_map[str(group_id)] = {
			"id": int(group["id"]), "species_id": String(group["species_id"]),
			"member_ids": group["member_ids"].duplicate(), "leader_id": int(group["leader_id"]),
			"state": String(group["state"]), "target": [target.x, target.y],
		}
	return {
		"schema_version": SCHEMA_VERSION,
		"animals": animal_list,
		"groups": group_map,
		"background": background_map,
		"next_animal_id": next_animal_id,
		"next_group_id": next_group_id,
		"season_products": season_products.duplicate(true),
		"hunting_log": hunting_log.duplicate(true),
		"threats": threats.duplicate(true),
		"ownership_transfers": ownership_transfers.duplicate(true),
		"feed_records": feed_records.duplicate(true),
		"last_processed_season": last_processed_season,
		"current_season": current_season,
		"rng_state": str(rng.state),
		"wander_rng_state": str(wander_rng.state),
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
	if data.has("groups"):
		for group_key in data["groups"]:
			var raw_group: Dictionary = data["groups"][group_key]
			var member_ids: Array[int] = []
			for member_id in raw_group.get("member_ids", []):
				member_ids.append(int(member_id))
			var raw_target: Array = raw_group.get("target", [0.0, 0.0])
			var target := Vector2.ZERO
			if raw_target.size() == 2:
				target = Vector2(float(raw_target[0]), float(raw_target[1]))
			groups[int(group_key)] = {
				"id": int(raw_group.get("id", int(group_key))),
				"species_id": StringName(str(raw_group.get("species_id", ""))),
				"member_ids": member_ids,
				"leader_id": int(raw_group.get("leader_id", -1)),
				"state": StringName(str(raw_group.get("state", "WANDERING"))),
				"target": target,
			}
	else:
		_rebuild_groups()
	for entry in data.get("season_products", []):
		season_products.append(entry.duplicate(true))
	for entry in data.get("hunting_log", []):
		hunting_log.append(entry.duplicate(true))
	for entry in data.get("threats", []):
		threats.append(entry.duplicate(true))
	for entry in data.get("ownership_transfers", []):
		ownership_transfers.append(entry.duplicate(true))
	for entry in data.get("feed_records", []):
		feed_records.append(entry.duplicate(true))
	last_processed_season = str(data.get("last_processed_season", ""))
	current_season = str(data.get("current_season", "SPRING"))
	var saved_state := int(str(data.get("rng_state", "0")))
	if saved_state != 0:
		rng.state = saved_state
	var saved_wander := int(str(data.get("wander_rng_state", "0")))
	if saved_wander != 0:
		wander_rng.state = saved_wander
	animals_changed.emit()
