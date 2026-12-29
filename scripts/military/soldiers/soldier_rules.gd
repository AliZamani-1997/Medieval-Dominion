class_name SoldierRules
extends RefCounted
## Pure soldier formulas: skill progression, readiness evaluation and role eligibility
## (Soldier System §9, §10, §11, §13). Stateless; derived values are never stored.

const SERVICE_PROFESSIONAL := &"PROFESSIONAL"
const SERVICE_MILITIA := &"MILITIA"

const STATUS_ACTIVE_PROFESSIONAL := &"ACTIVE_PROFESSIONAL"
const STATUS_ACTIVE_MILITIA := &"ACTIVE_MILITIA"
const STATUS_ON_LEAVE := &"ON_LEAVE"
const STATUS_TEMPORARILY_UNAVAILABLE := &"TEMPORARILY_UNAVAILABLE"
const ACTIVE_STATUSES: Array[StringName] = [
	&"ACTIVE_PROFESSIONAL", &"ACTIVE_MILITIA", &"ON_LEAVE", &"TEMPORARILY_UNAVAILABLE",
]

const READINESS_READY := &"READY"
const READINESS_READY_WITH_LIMITATIONS := &"READY_WITH_LIMITATIONS"
const READINESS_RESTING := &"RESTING"
const READINESS_TRAINING := &"TRAINING"
const READINESS_TEMPORARILY_UNAVAILABLE := &"TEMPORARILY_UNAVAILABLE"
const READINESS_RECOVERING := &"RECOVERING"
const READINESS_UNAVAILABLE := &"UNAVAILABLE"

const MORALE_HIGH := &"HIGH"
const MORALE_STEADY := &"STEADY"
const MORALE_LOW := &"LOW"
const MORALE_BROKEN := &"BROKEN"

## Skill level to 0..100 score for performance and suitability math.
const SKILL_SCORE_PER_LEVEL := 4.0
const EQUIPMENT_BROKEN_PENALTY := 10.0


static func skill_level(profile: SoldierServiceProfile, skill_id: StringName) -> int:
	if profile == null:
		return 0
	var record: Dictionary = profile.skills.get(skill_id, {})
	return int(record.get("level", 0))


static func skill_xp(profile: SoldierServiceProfile, skill_id: StringName) -> float:
	if profile == null:
		return 0.0
	var record: Dictionary = profile.skills.get(skill_id, {})
	return float(record.get("xp", 0.0))


static func skill_score(profile: SoldierServiceProfile, skill_id: StringName) -> float:
	return clampf(float(skill_level(profile, skill_id)) * SKILL_SCORE_PER_LEVEL, 0.0, 100.0)


static func xp_to_next(skill_def: SkillDefinition, level: int) -> float:
	return skill_def.base_xp + skill_def.xp_growth * float(level)


static func add_skill_xp(profile: SoldierServiceProfile, skill_def: SkillDefinition,
		amount: float) -> Dictionary:
	## Adds XP and levels the skill up; bounded by max_level. Returns levels gained.
	if profile == null or skill_def == null or amount <= 0.0:
		return {"levels_gained": 0, "level": skill_level(profile, skill_def.skill_id) if skill_def != null else 0}
	var skill_id := skill_def.skill_id
	if not profile.skills.has(skill_id):
		profile.skills[skill_id] = {"level": 0, "xp": 0.0}
	var record: Dictionary = profile.skills[skill_id]
	record["xp"] = float(record.get("xp", 0.0)) + amount
	var gained := 0
	while int(record.get("level", 0)) < skill_def.max_level:
		var need := xp_to_next(skill_def, int(record["level"]))
		if float(record["xp"]) + 0.0001 < need:
			break
		record["xp"] = float(record["xp"]) - need
		record["level"] = int(record["level"]) + 1
		gained += 1
	if int(record["level"]) >= skill_def.max_level:
		record["xp"] = 0.0
	return {"levels_gained": gained, "level": int(record["level"])}


static func morale_state(morale: float) -> StringName:
	if morale >= 70.0:
		return MORALE_HIGH
	if morale >= 45.0:
		return MORALE_STEADY
	if morale >= 25.0:
		return MORALE_LOW
	return MORALE_BROKEN


static func has_missing_role_equipment(profile: SoldierServiceProfile, summary: Dictionary,
		role: SoldierRoleDefinition) -> bool:
	## True when the role's required equipment slots are empty, broken or of a wrong tag.
	if summary == null:
		return true
	if role == null:
		return int(summary.get("assigned_count", 0)) == 0
	var items: Dictionary = summary.get("items", {})
	for slot in role.required_equipment:
		var slot_name := StringName(slot)
		var tags: Array = role.required_equipment[slot]
		var item: Dictionary = items.get(slot_name, {})
		if item.is_empty():
			return true
		if float(item.get("condition_ratio", 0.0)) <= 0.0:
			return true
		if not tags.is_empty():
			var matched := false
			var item_tags: Array = item.get("tags", [])
			for tag in tags:
				if item_tags.has(StringName(tag)):
					matched = true
					break
			if not matched:
				return true
	return false


static func readiness_score(profile: SoldierServiceProfile, person: PersonData, summary: Dictionary,
		policy: ServicePolicy) -> float:
	## 0..100 readiness evaluation from health, fatigue and equipment. Never stored.
	if profile == null or person == null:
		return 0.0
	var fatigue := clampf(profile.fatigue(), 0.0, 100.0)
	var health := person.attr("resilience")
	var score := 100.0 - fatigue * 0.4 - maxf(0.0, 40.0 - health) * 0.75
	if summary != null:
		if int(summary.get("assigned_count", 0)) == 0:
			score -= 5.0
		score -= EQUIPMENT_BROKEN_PENALTY * float(int(summary.get("broken_count", 0)))
	if profile.service_status == STATUS_ON_LEAVE \
			or profile.service_status == STATUS_TEMPORARILY_UNAVAILABLE:
		score -= 30.0
	if profile.active_training_id >= 0:
		score -= 5.0
	return clampf(score, 0.0, 100.0)


static func evaluate_readiness(profile: SoldierServiceProfile, person: PersonData,
		summary: Dictionary, policy: ServicePolicy, role: SoldierRoleDefinition) -> StringName:
	## Readiness summarizes availability; underlying values stay authoritative.
	if profile == null or not ACTIVE_STATUSES.has(profile.service_status):
		return READINESS_UNAVAILABLE
	if profile.service_status == STATUS_ON_LEAVE \
			or profile.service_status == STATUS_TEMPORARILY_UNAVAILABLE:
		return READINESS_TEMPORARILY_UNAVAILABLE
	if person == null or not person.alive or person.departed:
		return READINESS_UNAVAILABLE
	if profile.active_training_id >= 0:
		return READINESS_TRAINING
	if person.attr("resilience") < policy.recovering_health_threshold:
		return READINESS_RECOVERING
	var fatigue := profile.fatigue()
	if fatigue >= policy.fatigue_rest_threshold:
		return READINESS_RESTING
	if fatigue >= policy.fatigue_limited_threshold:
		return READINESS_READY_WITH_LIMITATIONS
	if has_missing_role_equipment(profile, summary, role):
		return READINESS_READY_WITH_LIMITATIONS
	if summary != null and int(summary.get("broken_count", 0)) > 0:
		return READINESS_READY_WITH_LIMITATIONS
	return READINESS_READY


static func role_suitability(profile: SoldierServiceProfile, person: PersonData,
		role: SoldierRoleDefinition) -> float:
	## 0..100 suitability of a person for a role from attributes and military skills.
	if profile == null or person == null or role == null:
		return 0.0
	var total_weight := 0.0
	var total := 0.0
	for key in role.attribute_weights:
		var weight := float(role.attribute_weights[key])
		total_weight += weight
		total += person.attr(str(key)) * weight
	for key in role.skill_weights:
		var weight := float(role.skill_weights[key])
		total_weight += weight
		total += skill_score(profile, StringName(key)) * weight
	if total_weight <= 0.0:
		return 50.0
	return clampf(total / total_weight, 0.0, 100.0)


static func evaluate_role(profile: SoldierServiceProfile, person: PersonData,
		role: SoldierRoleDefinition, summary: Dictionary, policy: ServicePolicy) -> Dictionary:
	## Returns eligibility, every missing requirement and a suitability score.
	## Never assigns the role by itself.
	var missing: Array[String] = []
	if profile == null or person == null or not person.alive or person.departed:
		missing.append("person")
	if profile != null and not role.allowed_service_types.is_empty() \
			and not role.allowed_service_types.has(profile.service_type):
		missing.append("service_type")
	for skill_id in role.required_skills:
		if profile == null or skill_level(profile, StringName(skill_id)) < int(role.required_skills[skill_id]):
			missing.append("skill:%s" % str(skill_id))
	if profile != null and readiness_score(profile, person, summary, policy) < role.min_readiness:
		missing.append("readiness")
	var items: Dictionary = summary.get("items", {}) if summary != null else {}
	for slot in role.required_equipment:
		var slot_name := StringName(slot)
		var tags: Array = role.required_equipment[slot]
		var item: Dictionary = items.get(slot_name, {})
		if item.is_empty():
			missing.append("equipment:%s" % str(slot))
		elif float(item.get("condition_ratio", 0.0)) <= 0.0:
			missing.append("equipment_broken:%s" % str(slot))
		elif not tags.is_empty():
			var matched := false
			var item_tags: Array = item.get("tags", [])
			for tag in tags:
				if item_tags.has(StringName(tag)):
					matched = true
					break
			if not matched:
				missing.append("equipment:%s" % str(slot))
	return {
		"eligible": missing.is_empty(),
		"missing": missing,
		"suitability": role_suitability(profile, person, role),
	}
