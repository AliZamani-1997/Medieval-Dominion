class_name ServicePolicy
extends Resource
## Configurable service policy (Soldier System §25): recruitment, wages, militia
## compensation, leave, promotion, morale and training limits. Balance data only.

@export var policy_id: StringName = &"default"

# Wages and compensation (hundredths of a coin).
@export var professional_wage: int = 3500
@export var rank_wage_multipliers: Array[float] = [1.0, 1.25, 1.5]
@export var leave_wage_factor: float = 0.5
@export var militia_compensation_per_season: int = 1500
## Share of civilian work output while a militia member is mobilized.
@export var militia_work_factor: float = 0.5

# Recruitment eligibility.
@export var professional_min_age: int = 18
@export var professional_max_age: int = 45
@export var militia_min_age: int = 18
## Call to arms (Character Behaviour System §5.1): adults 18-54 fight, 55+ defend near home.
@export var militia_max_age: int = 54
@export var professional_min_resilience: float = 15.0
@export var militia_min_resilience: float = 10.0
@export var retirement_age: int = 55

# Morale, fatigue and readiness.
@export var starting_morale: float = 60.0
@export var morale_baseline: float = 60.0
@export var morale_recovery_per_season: float = 15.0
@export var fatigue_recovery_per_season: float = 20.0
@export var fatigue_rest_threshold: float = 75.0
@export var fatigue_limited_threshold: float = 50.0
@export var training_max_fatigue: float = 70.0
@export var recovering_health_threshold: float = 25.0

# Progression per season of active service.
@export var experience_per_season: float = 4.0
@export var discipline_per_season: float = 0.5
@export var reliability_gain_per_season: float = 1.0
@export var cohesion_gain_per_season: float = 0.25
@export var leadership_gain_per_season: float = 0.1
@export var stress_resilience_gain_per_season: float = 0.25
## skill_id -> XP gained per season while serving.
@export var professional_skill_xp: Dictionary = {
	&"general_training": 8.0, &"physical_conditioning": 6.0, &"equipment_handling": 4.0,
}
@export var militia_skill_xp: Dictionary = {
	&"general_training": 3.0, &"physical_conditioning": 2.0,
}

# Promotion thresholds per rank step (index 0 = promotion to rank 1).
@export var promotion_experience: Array[float] = [60.0, 180.0]
@export var promotion_leadership: Array[float] = [35.0, 55.0]
@export var promotion_discipline: Array[float] = [45.0, 65.0]
