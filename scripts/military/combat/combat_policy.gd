class_name CombatPolicy
extends Resource
## Call to arms, combat, morale, wounds and formation numbers (Character Behaviour System
## §5, §6). All values are starting values and live in resources/military/combat/.

@export var policy_id: StringName = &"default"

# Call to arms (§5.1, §5.2).
## Adults from this age to fight_max_age with health >= fight_min_health answer as fighters.
@export var fight_min_age: int = 18
@export var fight_max_age: int = 54
@export var fight_min_health: float = 40.0
## Adults from this age defend only near home.
@export var elder_age: int = 55
## Optional policy: keep one parent of young children at home.
@export var keep_one_parent_home: bool = false
@export var young_child_age: int = 18
## Fetching and putting on gear: 2-8 s (2 s base + 1.5 s per piece, capped).
@export var gear_base_seconds: float = 2.0
@export var gear_seconds_per_piece: float = 1.5
@export var gear_max_seconds: float = 8.0

# Combat formulas (§5.5).
@export var hit_base: float = 0.65
@export var hit_skill_divisor: float = 200.0
@export var hit_min: float = 0.15
@export var hit_max: float = 0.95
@export var block_base_factor: float = 0.5
@export var block_skill_divisor: float = 200.0
@export var damage_strength_base: float = 0.7
@export var damage_strength_divisor: float = 167.0
@export var damage_resilience_divisor: float = 500.0
@export var base_walk_speed: float = 1.7
@export var protection_cap: float = 0.65

# Morale (§5.6).
@export var morale_base: float = 40.0
@export var morale_spirit: float = 0.3
@export var morale_discipline: float = 0.2
@export var morale_ally_falls: float = -10.0
@export var morale_low_health: float = -10.0
@export var morale_outnumbered: float = -15.0
@export var morale_leader_near: float = 10.0
@export var morale_defending_home: float = 15.0
@export var morale_flee_threshold: float = 25.0
@export var rally_seconds: float = 10.0
@export var leader_radius: float = 10.0
@export var ally_fall_radius: float = 10.0
@export var low_health_threshold: float = 40.0
@export var outnumbered_ratio: float = 2.0

# Falling, wounds and death (§5.7).
@export var death_chance_base: float = 0.35
@export var death_chance_healer: float = 0.20
@export var death_chance_armour: float = 0.10
@export var death_chance_min: float = 0.05
@export var survivor_health: float = 10.0
@export var scar_chance: float = 0.20
@export var scar_attribute_penalty: float = 5.0
@export var scar_discipline_bonus: float = 5.0
@export var wound_recovery_per_season: float = 45.0

# Formations (§5.8).
@export var shield_wall_block_bonus: float = 0.15
@export var shield_wall_speed_multiplier: float = 0.6
@export var loose_missile_hit_multiplier: float = 0.75

# Field of an encounter.
@export var tick_seconds: float = 0.25
@export var enemy_start_distance: float = 12.0
@export var defender_spacing: float = 1.2
@export var home_defence_distance: float = 3.0

## Hostile kinds the village can face (wolves, boar, bandits). Starting values.
@export var hostile_profiles: Dictionary = {
	"wolf": {
		"name": "Wolf", "health": 35.0, "damage": 10.0, "reach": 1.0, "attack_seconds": 1.2,
		"skill": 30.0, "resilience": 30.0, "speed": 5.5, "morale": 60.0, "armour": 0.0, "ranged": false,
	},
	"boar": {
		"name": "Boar", "health": 60.0, "damage": 16.0, "reach": 1.0, "attack_seconds": 1.6,
		"skill": 20.0, "resilience": 45.0, "speed": 5.0, "morale": 70.0, "armour": 0.0, "ranged": false,
	},
	"bandit": {
		"name": "Bandit", "health": 70.0, "damage": 16.0, "reach": 1.2, "attack_seconds": 1.4,
		"skill": 40.0, "resilience": 35.0, "speed": 4.5, "morale": 60.0, "armour": 0.10, "ranged": false,
	},
	"bandit_archer": {
		"name": "Bandit archer", "health": 55.0, "damage": 12.0, "reach": 18.0, "attack_seconds": 2.5,
		"skill": 35.0, "resilience": 30.0, "speed": 4.2, "morale": 55.0, "armour": 0.0, "ranged": true,
	},
}
