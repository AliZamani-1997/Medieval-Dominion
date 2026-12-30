class_name SoldierServiceProfile
extends RefCounted
## Military service profile of one existing Society Person (Soldier System §5).
## One person has at most one active profile; identity, family and household stay in Society.

var service_profile_id: int = 0
var person_id: int = 0
## PROFESSIONAL or MILITIA.
var service_type: StringName = &""
var service_status: StringName = &""
var recruitment_date: String = ""
var service_start_date: String = ""
var service_end_date: String = ""
## Index into ServicePolicy.rank_wage_multipliers.
var rank_index: int = 0
var assigned_role_id: StringName = &""
## Reference only: the future Military Unit System owns units and command.
var unit_id: int = -1
var commander_person_id: int = -1
var training_state: StringName = &"IDLE"
var morale_state: StringName = &"STEADY"
var readiness_state: StringName = &"UNAVAILABLE"
## Military-specific attributes (0..100): military_experience, discipline,
## cohesion_affinity, leadership, service_reliability, stress_resilience.
var military: Dictionary = {}
## Temporary conditions: fatigue, morale, stress (0..100).
var condition: Dictionary = {"fatigue": 0.0, "morale": 60.0, "stress": 0.0}
## skill_id -> {"level": int, "xp": float}; learned data, never copied genetic traits.
var skills: Dictionary = {}
## Character Behaviour System §6 combat skills 0..100 (melee, archery, defence, ...), kept in
## step with the person's record while service is active.
var combat_skills: Dictionary = {}
var seasons_served: int = 0
var unpaid_wages: int = 0
var unpaid_compensation: int = 0
var compensation_settled: bool = false
## Civilian occupation kept for militia and restored after professional service.
var civilian_job_id: StringName = &""
var loadout_id: int = -1
var active_training_id: int = -1
## Idempotence guards: last season processed / last season wages paid.
var last_processed_season: String = ""
var last_paid_season: String = ""
## NEAR or DISTANT simulation mode; identity and state are shared.
var simulation_mode: StringName = &"NEAR"
var history: Array[Dictionary] = []


func is_active() -> bool:
	return SoldierRules.ACTIVE_STATUSES.has(service_status)


func military_attr(key: String) -> float:
	return float(military.get(key, 0.0))


func fatigue() -> float:
	return float(condition.get("fatigue", 0.0))


func morale() -> float:
	return float(condition.get("morale", 60.0))
