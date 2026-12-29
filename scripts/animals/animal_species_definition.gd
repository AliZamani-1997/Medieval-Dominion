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
# Threat profile.
@export var aggression: float = 0.0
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
## Products per season for an adult domestic female at full condition: good -> amount.
@export var products: Dictionary = {}
# Hunting yields at full condition.
@export var hunt_meat: float = 0.0
@export var hunt_hide: float = 0.0
# Background population rates per season.
@export var background_growth: float = 0.08
@export var background_mortality: float = 0.06
@export var background_min: int = 2


func breeds_in(season_name: String) -> bool:
	return breeding_seasons.is_empty() or breeding_seasons.has(StringName(season_name))
