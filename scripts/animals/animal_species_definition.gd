class_name AnimalSpeciesDefinition
extends Resource
## Static species definition (Animal System §5, §22). One .tres per species in
## res://resources/animals/. Behavior values live here, never in the manager.

@export var species_id: StringName = &""
@export var display_name: String = ""
## herbivore, omnivore, carnivore or domestic.
@export var category: StringName = &"herbivore"
## Visual model key in res://assets/models/ ("" = no model yet).
@export var model_key: String = ""
## Life cycle (1 season = 1 year of age).
@export var mature_age_seasons: float = 2.0
@export var senior_age_seasons: float = 8.0
@export var lifespan_seasons: float = 13.0
## solitary, herd or pack.
@export var social_structure: StringName = &"solitary"
@export var group_size: int = 1
@export var habitat: StringName = &"forest"
## Background population capacity of the distant wilds for this species.
@export var habitat_capacity: int = 20
@export var base_health: float = 100.0
@export var base_strength: float = 50.0
@export var base_speed: float = 50.0
@export var base_defense: float = 30.0
# Threat profile (Animal System §11).
@export var aggression: float = 0.0
@export var fear_threshold: float = 0.5
@export var detection_range: float = 12.0
@export var defend_threshold: float = 0.6
@export var can_defend: bool = false
@export var can_attack_workers: bool = false
@export var can_attack_livestock: bool = false
@export var threat_chance_per_season: float = 0.0
# Reproduction profile.
@export var breeding_seasons: Array[StringName] = []
@export var gestation_seasons: int = 1
@export var litter_min: int = 1
@export var litter_max: int = 1
@export var recovery_seasons: int = 1
# Domestication and husbandry.
@export var domesticatable: bool = false
@export var domestication_threshold: int = 3
## Food units an adult domestic animal eats per season from the owner household.
@export var feed_per_season: float = 0.0
## Products per season for an adult domestic female at full condition: good -> amount.
@export var products: Dictionary = {}
# Animal work (Animal System §14.2): role (e.g. "plow") and output bonus for the owner.
@export var work_role: StringName = &""
@export var work_bonus: float = 0.0
## Extra population states allowed beyond the defaults derived from category/flags.
@export var supported_states: Array[StringName] = []
# Hunting yields at full condition.
@export var hunt_meat: float = 0.0
@export var hunt_hide: float = 0.0
# Background population rates per season.
@export var background_growth: float = 0.08
@export var background_mortality: float = 0.06
@export var background_min: int = 2


func breeds_in(season_name: String) -> bool:
	return breeding_seasons.is_empty() or breeding_seasons.has(StringName(season_name))


func states() -> Array[StringName]:
	## Supported behavior states (Animal System §10.1, §24): base states for every animal,
	## social states for herd/pack species, threat states from the profile, mate/food states
	## for animals that breed or feed, and any extra states listed in the resource.
	var result: Array[StringName] = [
		AnimalData.STATE_IDLE, AnimalData.STATE_WANDERING, AnimalData.STATE_RESTING,
		AnimalData.STATE_FLEEING, AnimalData.STATE_INJURED, AnimalData.STATE_DEAD,
	]
	if social_structure != &"solitary":
		result.append(AnimalData.STATE_SOCIALIZING)
	if category != &"domestic":
		result.append(AnimalData.STATE_SEARCHING_FOOD)
		result.append(AnimalData.STATE_EATING)
		result.append(AnimalData.STATE_DRINKING)
		result.append(AnimalData.STATE_SEEKING_MATE)
	else:
		result.append(AnimalData.STATE_EATING)
	if can_defend or aggression >= 0.5:
		result.append(AnimalData.STATE_DEFENDING)
	if can_attack_workers or can_attack_livestock or aggression >= 0.8:
		result.append(AnimalData.STATE_ATTACKING)
	for extra in supported_states:
		if not result.has(extra):
			result.append(extra)
	return result


func supports_state(state: StringName) -> bool:
	return states().has(state)
