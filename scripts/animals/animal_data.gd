class_name AnimalData
extends RefCounted
## One individual animal record (Animal System §4). Stable animal_id; alive and dead are
## mutually exclusive; identity survives save/load, domestication and simulation levels.

const MALE := 0
const FEMALE := 1

const STAGE_JUVENILE := &"JUVENILE"
const STAGE_ADOLESCENT := &"ADOLESCENT"
const STAGE_ADULT := &"ADULT"
const STAGE_SENIOR := &"SENIOR"

## Supported behavior states (Animal System §10.1).
const STATE_IDLE := &"IDLE"
const STATE_WANDERING := &"WANDERING"
const STATE_SEARCHING_FOOD := &"SEARCHING_FOOD"
const STATE_EATING := &"EATING"
const STATE_DRINKING := &"DRINKING"
const STATE_RESTING := &"RESTING"
const STATE_SLEEPING := &"SLEEPING"
const STATE_SOCIALIZING := &"SOCIALIZING"
const STATE_SEEKING_MATE := &"SEEKING_MATE"
const STATE_FLEEING := &"FLEEING"
const STATE_DEFENDING := &"DEFENDING"
const STATE_ATTACKING := &"ATTACKING"
const STATE_INJURED := &"INJURED"
const STATE_DEAD := &"DEAD"
const BEHAVIOR_STATES: Array[StringName] = [
	&"IDLE", &"WANDERING", &"SEARCHING_FOOD", &"EATING", &"DRINKING", &"RESTING",
	&"SLEEPING", &"SOCIALIZING", &"SEEKING_MATE", &"FLEEING", &"DEFENDING",
	&"ATTACKING", &"INJURED", &"DEAD",
]

const LEVEL_ACTIVE := &"ACTIVE"
const LEVEL_BACKGROUND := &"BACKGROUND"

const DOMESTICATION_WILD := &"WILD"
const DOMESTICATION_HABITUATED := &"HABITUATED"
const DOMESTICATION_TAMED := &"TAMED"
const DOMESTICATION_DOMESTICATED := &"DOMESTICATED"

var animal_id: int = 0
var species_id: StringName = &""
var sex: int = MALE
## Season index (year * 4 + season ordinal) at birth.
var birth_season: float = 0.0
var age_seasons: float = 0.0
var health: float = 100.0
var strength: float = 50.0
var speed: float = 50.0
var defense: float = 30.0
## 0 (fed) .. 100 (starving).
var hunger: float = 0.0
## Body condition 0..1.
var condition: float = 1.0
var behavior_state: StringName = STATE_IDLE
var group_id: int = -1
## Household id for domestic animals; -1 for wild animals (ownership, Animal System §13.2).
var owner_id: int = -1
## Person id who cares for or works with the animal; -1 = none. Custody is separate from
## ownership: a caretaker never becomes the owner (Animal System §13.2, invariant 9).
var custodian_person_id: int = -1
## Work role assigned by the owner (e.g. "plow"); empty = none (Animal System §14.2).
var work_role: StringName = &""
## Controlled breeding switch; owners may disable breeding for a domestic animal.
var breeding_allowed: bool = true
var domestication_state: StringName = DOMESTICATION_WILD
var habituation: int = 0
var parent_ids: Array[int] = []
## Father of the current pregnancy (reference only).
var sire_id: int = -1
## Seasons of pregnancy left; 0 = not pregnant.
var pregnancy_seasons_left: int = 0
var last_birth_season: float = -99.0
var alive: bool = true
var simulation_level: StringName = LEVEL_ACTIVE
var region_id: StringName = &"village_wilds"
var position: Vector2 = Vector2.ZERO
var wander_target: Vector2 = Vector2.ZERO


func life_stage(species: AnimalSpeciesDefinition) -> StringName:
	if species == null:
		return STAGE_ADULT
	if age_seasons >= species.senior_age_seasons:
		return STAGE_SENIOR
	if age_seasons >= species.mature_age_seasons:
		return STAGE_ADULT
	if age_seasons >= species.mature_age_seasons * 0.5:
		return STAGE_ADOLESCENT
	return STAGE_JUVENILE


func is_adult(species: AnimalSpeciesDefinition) -> bool:
	return species != null and age_seasons >= species.mature_age_seasons


func is_female() -> bool:
	return sex == FEMALE


func is_wild() -> bool:
	return owner_id < 0


func to_dict() -> Dictionary:
	return {
		"animal_id": animal_id,
		"species_id": String(species_id),
		"sex": sex,
		"birth_season": birth_season,
		"age_seasons": age_seasons,
		"health": health,
		"strength": strength,
		"speed": speed,
		"defense": defense,
		"hunger": hunger,
		"condition": condition,
		"behavior_state": String(behavior_state),
		"group_id": group_id,
		"owner_id": owner_id,
		"custodian_person_id": custodian_person_id,
		"work_role": String(work_role),
		"breeding_allowed": breeding_allowed,
		"domestication_state": String(domestication_state),
		"habituation": habituation,
		"parent_ids": parent_ids.duplicate(),
		"sire_id": sire_id,
		"pregnancy_seasons_left": pregnancy_seasons_left,
		"last_birth_season": last_birth_season,
		"alive": alive,
		"simulation_level": String(simulation_level),
		"region_id": String(region_id),
		"position": [position.x, position.y],
		"wander_target": [wander_target.x, wander_target.y],
	}


static func from_dict(raw: Dictionary) -> AnimalData:
	var animal := AnimalData.new()
	animal.animal_id = int(raw.get("animal_id", 0))
	animal.species_id = StringName(str(raw.get("species_id", "")))
	animal.sex = int(raw.get("sex", MALE))
	animal.birth_season = float(raw.get("birth_season", 0.0))
	animal.age_seasons = float(raw.get("age_seasons", 0.0))
	animal.health = float(raw.get("health", 100.0))
	animal.strength = float(raw.get("strength", 50.0))
	animal.speed = float(raw.get("speed", 50.0))
	animal.defense = float(raw.get("defense", 30.0))
	animal.hunger = float(raw.get("hunger", 0.0))
	animal.condition = float(raw.get("condition", 1.0))
	animal.behavior_state = StringName(str(raw.get("behavior_state", "IDLE")))
	animal.group_id = int(raw.get("group_id", -1))
	animal.owner_id = int(raw.get("owner_id", -1))
	animal.custodian_person_id = int(raw.get("custodian_person_id", -1))
	animal.work_role = StringName(str(raw.get("work_role", "")))
	animal.breeding_allowed = bool(raw.get("breeding_allowed", true))
	animal.domestication_state = StringName(str(raw.get("domestication_state", "WILD")))
	animal.habituation = int(raw.get("habituation", 0))
	var parents: Array[int] = []
	for parent_id in raw.get("parent_ids", []):
		parents.append(int(parent_id))
	animal.parent_ids = parents
	animal.sire_id = int(raw.get("sire_id", -1))
	animal.pregnancy_seasons_left = int(raw.get("pregnancy_seasons_left", 0))
	animal.last_birth_season = float(raw.get("last_birth_season", -99.0))
	animal.alive = bool(raw.get("alive", true))
	animal.simulation_level = StringName(str(raw.get("simulation_level", "ACTIVE")))
	animal.region_id = StringName(str(raw.get("region_id", "village_wilds")))
	var pos: Array = raw.get("position", [0.0, 0.0])
	if pos.size() == 2:
		animal.position = Vector2(float(pos[0]), float(pos[1]))
	var target: Array = raw.get("wander_target", [0.0, 0.0])
	if target.size() == 2:
		animal.wander_target = Vector2(float(target[0]), float(target[1]))
	return animal
