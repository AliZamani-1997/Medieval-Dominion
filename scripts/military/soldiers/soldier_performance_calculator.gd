class_name SoldierPerformanceCalculator
extends RefCounted
## Centralized derived performance model (Soldier System §9).
## Formula version 1: derived values are recalculated from authoritative inputs and
## are never written back to person attributes, skills or profile state.

const FORMULA_VERSION := 1
## Equipment protection points to 0..100 score.
const PROTECTION_SCORE_SCALE := 1.5
## Equipment handling bonus maps to a 0..100 score around this base.
const HANDLING_SCORE_BASE := 50.0
const HANDLING_SCORE_PER_POINT := 5.0


static func compute(person: PersonData, profile: SoldierServiceProfile, equipment_summary: Dictionary,
		role: SoldierRoleDefinition, policy: ServicePolicy) -> Dictionary:
	if person == null or profile == null:
		return {}
	var health := person.attr("resilience")
	var fatigue := clampf(profile.fatigue(), 0.0, 100.0)
	var morale := clampf(profile.morale(), 0.0, 100.0)
	var experience := clampf(profile.military_attr("military_experience"), 0.0, 100.0)
	var discipline := clampf(profile.military_attr("discipline"), 0.0, 100.0)
	var cohesion := clampf(profile.military_attr("cohesion_affinity"), 0.0, 100.0)
	var leadership := clampf(profile.military_attr("leadership"), 0.0, 100.0)
	var general := SoldierRules.skill_score(profile, &"general_training")
	var handling_skill := SoldierRules.skill_score(profile, &"equipment_handling")
	var conditioning := SoldierRules.skill_score(profile, &"physical_conditioning")
	var coordination := SoldierRules.skill_score(profile, &"group_coordination")

	# Temporary condition factors: fatigue 0.5..1.0, morale 0.6..1.0, health 0.5..1.0.
	var fatigue_factor := 1.0 - fatigue / 200.0
	var morale_factor := 0.6 + morale / 250.0
	var health_factor := 0.5 + health / 200.0

	var summary := equipment_summary if equipment_summary != null else EquipmentRules.empty_summary()
	var protection := float(summary.get("protection", 0.0))
	var attack := float(summary.get("attack", 0.0))
	var mobility_bonus := float(summary.get("mobility", 0.0))
	var handling_bonus := float(summary.get("handling", 0.0))
	var readiness := SoldierRules.readiness_score(profile, person, summary, policy)

	var physical := person.attr("strength") * 0.45 + person.attr("speed") * 0.25 + health * 0.30
	var service_effectiveness := clampf(
		(0.45 * physical + 0.15 * experience + 0.20 * general + 0.20 * conditioning)
			* fatigue_factor * morale_factor * health_factor, 0.0, 100.0)
	var endurance := clampf(0.55 * health + 0.25 * conditioning + 0.20 * (100.0 - fatigue), 0.0, 100.0)
	var handling_score := clampf(HANDLING_SCORE_BASE + handling_bonus * HANDLING_SCORE_PER_POINT,
		0.0, 100.0)
	var equipment_proficiency := clampf(
		0.40 * handling_skill + 0.20 * general + 0.20 * handling_score + 0.20 * experience,
		0.0, 100.0)
	var movement := clampf(
		0.60 * person.attr("speed") + 0.20 * health + 0.20 * conditioning + mobility_bonus * 100.0,
		0.0, 100.0) * fatigue_factor
	var protection_score := clampf(protection * PROTECTION_SCORE_SCALE, 0.0, 100.0)
	var defensive_readiness := clampf(0.70 * protection_score + 0.30 * readiness, 0.0, 100.0)
	var suitability := SoldierRules.role_suitability(profile, person, role)
	var role_suitability := 0.0
	if role != null:
		role_suitability = clampf(0.70 * suitability + 0.30 * equipment_proficiency, 0.0, 100.0)
	var group_reliability := clampf(
		0.35 * discipline + 0.25 * coordination + 0.20 * cohesion + 0.20 * morale + 0.05 * leadership,
		0.0, 100.0)
	var power := clampf(
		0.30 * service_effectiveness + 0.20 * defensive_readiness + 0.15 * role_suitability
			+ 0.15 * equipment_proficiency + 0.10 * group_reliability + 0.10 * movement,
		0.0, 100.0)
	return {
		"formula_version": FORMULA_VERSION,
		"service_effectiveness": service_effectiveness,
		"role_suitability": role_suitability,
		"movement": movement,
		"endurance": endurance,
		"equipment_proficiency": equipment_proficiency,
		"defensive_readiness": defensive_readiness,
		"group_reliability": group_reliability,
		"attack": attack,
		"protection": protection,
		"readiness": readiness,
		"power": power,
	}
