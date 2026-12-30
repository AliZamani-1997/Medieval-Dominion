class_name MilitaryManager
extends Node
## Soldier System manager (docs/rules/Medieval_Dominion_Soldier_System.md).
## Owns military service profiles attached to existing Society persons, recruitment,
## militia mobilization, lifecycle transitions, roles, training, morale, wages and
## readiness. Equipment stays authoritative in EquipmentManager; family, household,
## occupation and economy data stay authoritative in Society/Treasury.

signal state_changed
signal soldier_service_started(person_id: int, service_type: StringName)
signal soldier_service_ended(person_id: int, service_type: StringName, reason: String)
signal soldier_role_changed(person_id: int, old_role_id: StringName, new_role_id: StringName)
signal soldier_training_started(person_id: int, program_id: StringName)
signal soldier_training_completed(person_id: int, program_id: StringName)
signal soldier_skill_progressed(person_id: int, skill_id: StringName)
signal soldier_readiness_changed(person_id: int, old_state: StringName, new_state: StringName)
signal soldier_leave_started(person_id: int)
signal soldier_leave_completed(person_id: int)
signal soldier_died(person_id: int)

const POLICY_PATH := "res://resources/military/service_policy.tres"
const SKILL_DIR := "res://resources/military/skills"
const ROLE_DIR := "res://resources/military/roles"
const TRAINING_DIR := "res://resources/military/training"

const PROFESSIONAL := &"PROFESSIONAL"
const MILITIA := &"MILITIA"

const STATUS_RECRUITMENT_PENDING := &"RECRUITMENT_PENDING"
const STATUS_ACTIVE_PROFESSIONAL := &"ACTIVE_PROFESSIONAL"
const STATUS_ON_LEAVE := &"ON_LEAVE"
const STATUS_TEMPORARILY_UNAVAILABLE := &"TEMPORARILY_UNAVAILABLE"
const STATUS_DISCHARGED := &"DISCHARGED"
const STATUS_RETIRED := &"RETIRED"
const STATUS_DIED := &"DIED"
const STATUS_RECRUITMENT_REJECTED := &"RECRUITMENT_REJECTED"
const STATUS_MOBILIZATION_PENDING := &"MOBILIZATION_PENDING"
const STATUS_ACTIVE_MILITIA := &"ACTIVE_MILITIA"
const STATUS_DEMOBILIZED := &"DEMOBILIZED"
const STATUS_MOBILIZATION_REJECTED := &"MOBILIZATION_REJECTED"
const STATUS_MOBILIZATION_CANCELLED := &"MOBILIZATION_CANCELLED"

## Explicit validated service transition table (Soldier System §7).
const ALLOWED_TRANSITIONS: Dictionary = {
	&"RECRUITMENT_PENDING": [&"ACTIVE_PROFESSIONAL", &"RECRUITMENT_REJECTED"],
	&"ACTIVE_PROFESSIONAL": [&"ON_LEAVE", &"TEMPORARILY_UNAVAILABLE", &"DISCHARGED", &"RETIRED", &"DIED"],
	&"ON_LEAVE": [&"ACTIVE_PROFESSIONAL", &"ACTIVE_MILITIA", &"TEMPORARILY_UNAVAILABLE",
		&"DISCHARGED", &"RETIRED", &"DEMOBILIZED", &"DIED"],
	&"TEMPORARILY_UNAVAILABLE": [&"ACTIVE_PROFESSIONAL", &"ACTIVE_MILITIA", &"ON_LEAVE",
		&"DISCHARGED", &"RETIRED", &"DEMOBILIZED", &"DIED"],
	&"MOBILIZATION_PENDING": [&"ACTIVE_MILITIA", &"MOBILIZATION_REJECTED", &"MOBILIZATION_CANCELLED"],
	&"ACTIVE_MILITIA": [&"ON_LEAVE", &"TEMPORARILY_UNAVAILABLE", &"DEMOBILIZED", &"DIED"],
}

const HISTORY_SOURCE := "soldier_system"
const NEAR_SIMULATION := &"NEAR"
const DISTANT_SIMULATION := &"DISTANT"
## Starting government workshop stock (material units).
const STARTING_STORE: Dictionary = {
	"wood": 30.0, "stone": 15.0, "iron": 12.0, "copper": 6.0, "leather": 8.0, "cloth": 6.0,
}

var society: PopulationManager = null
var equipment: EquipmentManager = EquipmentManager.new()
var policy: ServicePolicy = null
var skills: Dictionary = {}     # StringName -> SkillDefinition
var roles: Dictionary = {}      # StringName -> SoldierRoleDefinition
var programs: Dictionary = {}   # StringName -> TrainingProgram
var profiles: Dictionary = {}   # int profile_id -> SoldierServiceProfile (active + archived)
var active_by_person: Dictionary = {}   # int person_id -> profile_id
var sessions: Dictionary = {}   # int session_id -> TrainingSession
var next_profile_id: int = 1
var next_session_id: int = 1
var next_history_id: int = 1
var rng := RandomNumberGenerator.new()


# ------------------------------------------------------------------ setup

func setup(society_ref: PopulationManager, seed_value: int = 1, with_starting_store: bool = true) -> void:
	society = society_ref
	rng.seed = seed_value
	policy = load(POLICY_PATH) as ServicePolicy
	if policy == null:
		policy = ServicePolicy.new()
	_load_catalog()
	_reset_state()
	equipment.setup(society.treasury, society.market, seed_value)
	equipment.society = society
	if with_starting_store:
		for good in STARTING_STORE:
			equipment.store[good] = float(STARTING_STORE[good])
	society.attach_military(self)
	state_changed.emit()


func _load_catalog() -> void:
	skills.clear()
	roles.clear()
	programs.clear()
	for path in _tres_paths(SKILL_DIR):
		var res := load(path)
		if res is SkillDefinition:
			skills[res.skill_id] = res
	for path in _tres_paths(ROLE_DIR):
		var res := load(path)
		if res is SoldierRoleDefinition:
			roles[res.role_id] = res
	for path in _tres_paths(TRAINING_DIR):
		var res := load(path)
		if res is TrainingProgram:
			programs[res.program_id] = res


func _tres_paths(dir_path: String) -> Array[String]:
	var paths: Array[String] = []
	var files := DirAccess.get_files_at(dir_path)
	if files == null:
		return paths
	var sorted_files: Array[String] = []
	for file_name in files:
		if file_name.ends_with(".tres"):
			sorted_files.append(file_name)
	sorted_files.sort()
	for file_name in sorted_files:
		paths.append("%s/%s" % [dir_path, file_name])
	return paths


func _reset_state() -> void:
	profiles.clear()
	active_by_person.clear()
	sessions.clear()
	next_profile_id = 1
	next_session_id = 1
	next_history_id = 1


func _label() -> String:
	if society == null or society.treasury == null:
		return ""
	return society.treasury.season_label


# ------------------------------------------------------------------ queries

func active_profile(person_id: int) -> SoldierServiceProfile:
	var profile_id := int(active_by_person.get(person_id, -1))
	var profile: SoldierServiceProfile = profiles.get(profile_id)
	if profile != null and profile.is_active():
		return profile
	return null


func profile_of(person_id: int) -> SoldierServiceProfile:
	## Latest profile of a person, active or archived.
	var best: SoldierServiceProfile = null
	for profile in profiles.values():
		if profile.person_id == person_id:
			if best == null or profile.service_profile_id > best.service_profile_id:
				best = profile
	return best


func is_professional_active(person_id: int) -> bool:
	var profile := active_profile(person_id)
	return profile != null and profile.service_type == PROFESSIONAL


func is_militia_active(person_id: int) -> bool:
	var profile := active_profile(person_id)
	return profile != null and profile.service_type == MILITIA


func active_count() -> int:
	return active_by_person.size()


func professional_count() -> int:
	var count := 0
	for person_id in active_by_person:
		var profile := active_profile(int(person_id))
		if profile != null and profile.service_type == PROFESSIONAL:
			count += 1
	return count


func militia_count() -> int:
	var count := 0
	for person_id in active_by_person:
		var profile := active_profile(int(person_id))
		if profile != null and profile.service_type == MILITIA:
			count += 1
	return count


func work_factor(person_id: int) -> float:
	## Civilian output factor: mobilized militia works at reduced availability.
	var profile := active_profile(person_id)
	if profile == null:
		return 1.0
	if profile.service_type == MILITIA:
		return policy.militia_work_factor
	return 1.0


func skill_level(profile: SoldierServiceProfile, skill_id: StringName) -> int:
	return SoldierRules.skill_level(profile, skill_id)


func add_skill_xp(profile: SoldierServiceProfile, skill_id: StringName, amount: float) -> int:
	var skill_def: SkillDefinition = skills.get(skill_id)
	if skill_def == null or profile == null:
		return 0
	var result := SoldierRules.add_skill_xp(profile, skill_def, amount)
	var gained := int(result["levels_gained"])
	if gained > 0:
		_history(profile, "skill_progressed", {}, {
			"skill_id": String(skill_id), "level": int(result["level"]), "levels_gained": gained,
		})
		soldier_skill_progressed.emit(profile.person_id, skill_id)
	return gained


func _history(profile: SoldierServiceProfile, event_type: String, refs: Dictionary = {},
		payload: Dictionary = {}) -> void:
	var entry := {
		"event_id": next_history_id,
		"person_id": profile.person_id,
		"event_type": event_type,
		"timestamp": _label(),
		"refs": refs.duplicate(true),
		"payload": payload.duplicate(true),
		"source": HISTORY_SOURCE,
	}
	next_history_id += 1
	profile.history.append(entry)


# ------------------------------------------------------------------ transitions and readiness

func _can_transition(profile: SoldierServiceProfile, new_status: StringName) -> bool:
	var allowed: Array = ALLOWED_TRANSITIONS.get(profile.service_status, [])
	if not allowed.has(new_status):
		return false
	match new_status:
		&"ACTIVE_PROFESSIONAL", &"DISCHARGED", &"RETIRED":
			return profile.service_type == PROFESSIONAL
		&"ACTIVE_MILITIA", &"DEMOBILIZED":
			return profile.service_type == MILITIA
	return true


func _transition(profile: SoldierServiceProfile, new_status: StringName, reason: String,
		payload: Dictionary = {}) -> bool:
	if not _can_transition(profile, new_status):
		return false
	var old_status := profile.service_status
	profile.service_status = new_status
	var data: Dictionary = {"from": String(old_status), "to": String(new_status), "reason": reason}
	for key in payload:
		data[key] = payload[key]
	_history(profile, "service_transition", {}, data)
	_recompute_readiness(profile)
	return true


func _recompute_readiness(profile: SoldierServiceProfile) -> void:
	if profile == null or society == null:
		return
	var old_state := profile.readiness_state
	var person: PersonData = society.persons.get(profile.person_id)
	var summary := equipment.loadout_summary(profile.person_id)
	var role: SoldierRoleDefinition = roles.get(profile.assigned_role_id)
	var state := SoldierRules.evaluate_readiness(profile, person, summary, policy, role)
	profile.readiness_state = state
	if state != old_state:
		_history(profile, "readiness_changed", {}, {"from": String(old_state), "to": String(state)})
		soldier_readiness_changed.emit(profile.person_id, old_state, state)


func _create_profile(person: PersonData, service_type: StringName) -> SoldierServiceProfile:
	var profile := SoldierServiceProfile.new()
	profile.service_profile_id = next_profile_id
	next_profile_id += 1
	profile.person_id = person.id
	profile.service_type = service_type
	profile.service_status = STATUS_RECRUITMENT_PENDING if service_type == PROFESSIONAL \
		else STATUS_MOBILIZATION_PENDING
	profile.recruitment_date = _label()
	profile.service_start_date = ""
	profile.civilian_job_id = person.job_id
	var resilience := person.attr("resilience")
	var intellect := person.attr("intellect")
	profile.military = {
		"military_experience": 0.0,
		"discipline": clampf(20.0 + resilience * 0.15, 0.0, 100.0),
		"cohesion_affinity": clampf(20.0 + intellect * 0.15, 0.0, 100.0),
		"leadership": clampf(10.0 + intellect * 0.20, 0.0, 100.0),
		"service_reliability": 50.0,
		"stress_resilience": clampf(20.0 + resilience * 0.25, 0.0, 100.0),
	}
	profile.condition = {"fatigue": 0.0, "morale": policy.starting_morale, "stress": 0.0}
	profile.skills = {}
	for skill_id in skills:
		profile.skills[skill_id] = {"level": 0, "xp": 0.0}
	# Combat skills learned before service (guard training) carry into the service profile.
	profile.combat_skills = person.combat_skills.duplicate()
	profile.morale_state = SoldierRules.morale_state(policy.starting_morale)
	profiles[profile.service_profile_id] = profile
	return profile


func _check_candidate(person_id: int, service_type: StringName) -> Dictionary:
	if society == null or policy == null:
		return {"ok": false, "reason": "not_setup", "profile_id": -1}
	var person: PersonData = society.persons.get(person_id)
	if person == null or not person.alive or person.departed:
		return {"ok": false, "reason": "invalid_person", "profile_id": -1}
	if active_by_person.has(person_id):
		return {"ok": false, "reason": "already_in_service", "profile_id": -1}
	var min_age := policy.professional_min_age if service_type == PROFESSIONAL else policy.militia_min_age
	var max_age := policy.professional_max_age if service_type == PROFESSIONAL else policy.militia_max_age
	if person.age < min_age or person.age > max_age:
		return {"ok": false, "reason": "age", "profile_id": -1}
	var min_resilience := policy.professional_min_resilience if service_type == PROFESSIONAL \
		else policy.militia_min_resilience
	if person.attr("resilience") < min_resilience:
		return {"ok": false, "reason": "health", "profile_id": -1}
	return {"ok": true, "reason": "", "profile_id": -1}


# ------------------------------------------------------------------ recruitment and mobilization

func recruit_professional(person_id: int) -> Dictionary:
	## Hires an existing citizen as a professional soldier. Identity, family and household
	## stay intact; civilian work is released. A failed recruitment changes nothing.
	var check := _check_candidate(person_id, PROFESSIONAL)
	if not bool(check["ok"]):
		return check
	if society.treasury.balance("treasury") < policy.professional_wage:
		return {"ok": false, "reason": "insufficient_budget", "profile_id": -1}
	var person: PersonData = society.persons[person_id]
	var profile := _create_profile(person, PROFESSIONAL)
	if not _transition(profile, STATUS_ACTIVE_PROFESSIONAL, "recruited"):
		profiles.erase(profile.service_profile_id)
		return {"ok": false, "reason": "invalid_transition", "profile_id": -1}
	profile.service_start_date = _label()
	if person.job_id != &"":
		society.assign_job(person_id, &"")    # released before the active mapping exists
	active_by_person[person_id] = profile.service_profile_id
	_history(profile, "service_started", {}, {
		"service_type": "PROFESSIONAL", "wage": policy.professional_wage,
		"civilian_job_id": String(profile.civilian_job_id),
	})
	_recompute_readiness(profile)
	soldier_service_started.emit(person_id, PROFESSIONAL)
	state_changed.emit()
	return {"ok": true, "reason": "", "profile_id": profile.service_profile_id}


func mobilize_militia(person_id: int) -> Dictionary:
	## Temporarily mobilizes an ordinary citizen. Civilian occupation, household and family
	## records are preserved; civilian work availability is reduced while mobilized.
	var check := _check_candidate(person_id, MILITIA)
	if not bool(check["ok"]):
		return check
	var person: PersonData = society.persons[person_id]
	var profile := _create_profile(person, MILITIA)
	if not _transition(profile, STATUS_ACTIVE_MILITIA, "mobilized"):
		profiles.erase(profile.service_profile_id)
		return {"ok": false, "reason": "invalid_transition", "profile_id": -1}
	profile.service_start_date = _label()
	active_by_person[person_id] = profile.service_profile_id
	_history(profile, "service_started", {}, {
		"service_type": "MILITIA", "civilian_job_id": String(person.job_id),
	})
	_recompute_readiness(profile)
	soldier_service_started.emit(person_id, MILITIA)
	state_changed.emit()
	return {"ok": true, "reason": "", "profile_id": profile.service_profile_id}


func demobilize_militia(person_id: int) -> Dictionary:
	## Ends militia service, restores civilian availability, settles compensation once.
	var profile := active_profile(person_id)
	if profile == null or profile.service_type != MILITIA:
		return {"ok": false, "reason": "not_active_militia", "profile_id": -1, "compensation": 0}
	if not _can_transition(profile, STATUS_DEMOBILIZED):
		return {"ok": false, "reason": "invalid_transition", "profile_id": profile.service_profile_id, "compensation": 0}
	if profile.active_training_id >= 0:
		_cancel_training_silent(profile)
	_release_soldier_equipment(profile)
	var person: PersonData = society.persons.get(person_id)
	var paid := _settle_militia_compensation(profile, person)
	_transition(profile, STATUS_DEMOBILIZED, "demobilized")
	profile.service_end_date = _label()
	active_by_person.erase(person_id)
	_history(profile, "service_ended", {}, {
		"service_type": "MILITIA", "reason": "demobilized", "seasons_served": profile.seasons_served,
		"compensation_paid": paid, "unpaid_compensation": profile.unpaid_compensation,
	})
	soldier_service_ended.emit(person_id, MILITIA, "demobilized")
	state_changed.emit()
	return {"ok": true, "reason": "", "profile_id": profile.service_profile_id, "compensation": paid}


func discharge_professional(person_id: int) -> Dictionary:
	## Ends professional service after settling outstanding wages and equipment custody.
	var profile := active_profile(person_id)
	if profile == null or profile.service_type != PROFESSIONAL:
		return {"ok": false, "reason": "not_active_professional", "profile_id": -1}
	return _end_professional_service(profile, STATUS_DISCHARGED, "discharged")


func retire_professional(person_id: int) -> Dictionary:
	## Retirement ends professional service for eligible (older) soldiers.
	var profile := active_profile(person_id)
	if profile == null or profile.service_type != PROFESSIONAL:
		return {"ok": false, "reason": "not_active_professional", "profile_id": -1}
	var person: PersonData = society.persons.get(person_id)
	if person == null or person.age < policy.retirement_age:
		return {"ok": false, "reason": "not_eligible", "profile_id": profile.service_profile_id}
	return _end_professional_service(profile, STATUS_RETIRED, "retired")


func _end_professional_service(profile: SoldierServiceProfile, new_status: StringName,
		reason: String) -> Dictionary:
	if not _can_transition(profile, new_status):
		return {"ok": false, "reason": "invalid_transition", "profile_id": profile.service_profile_id}
	var person: PersonData = society.persons.get(profile.person_id)
	if profile.unpaid_wages > 0:
		var household: HouseholdData = society.household_of(person) if person != null else null
		if household == null or society.treasury.balance("treasury") < profile.unpaid_wages:
			return {"ok": false, "reason": "unpaid_wages", "profile_id": profile.service_profile_id}
		if not society.treasury.transfer("treasury", "house_%d" % household.id,
				profile.unpaid_wages, "soldier_wage_arrears"):
			return {"ok": false, "reason": "unpaid_wages", "profile_id": profile.service_profile_id}
		var settled := profile.unpaid_wages
		profile.unpaid_wages = 0
		_history(profile, "wage_arrears_paid", {}, {"amount": settled})
	if profile.active_training_id >= 0:
		_cancel_training_silent(profile)
	_release_soldier_equipment(profile)
	_transition(profile, new_status, reason)
	profile.service_end_date = _label()
	active_by_person.erase(profile.person_id)
	_restore_civilian_job(profile)
	_history(profile, "service_ended", {}, {"service_type": "PROFESSIONAL", "reason": reason})
	soldier_service_ended.emit(profile.person_id, PROFESSIONAL, reason)
	state_changed.emit()
	return {"ok": true, "reason": "", "profile_id": profile.service_profile_id}


func _restore_civilian_job(profile: SoldierServiceProfile) -> void:
	if profile.civilian_job_id == &"":
		return
	var person: PersonData = society.persons.get(profile.person_id)
	if person == null or not person.alive or person.departed:
		return
	if person.job_id != &"" or not society.jobs.has(profile.civilian_job_id):
		return
	society.assign_job(person.id, profile.civilian_job_id)


func _release_soldier_equipment(profile: SoldierServiceProfile) -> int:
	## Government items return to the armory; private items return to their owner's storage.
	var count := equipment.unassign_all(profile.person_id)
	profile.loadout_id = int(equipment.loadout_by_person.get(profile.person_id, -1))
	if count > 0:
		_history(profile, "equipment_returned", {}, {"count": count, "reason": "service_end"})
	return count


func _cancel_training_silent(profile: SoldierServiceProfile) -> void:
	if profile.active_training_id >= 0:
		var session: TrainingSession = sessions.get(profile.active_training_id)
		if session != null and session.is_active():
			session.status = TrainingSession.CANCELLED
			session.completed_at = _label()
	profile.active_training_id = -1
	profile.training_state = &"IDLE"


# ------------------------------------------------------------------ leave, absence, promotion

func start_leave(person_id: int) -> bool:
	## Professional leave: service continues at reduced wage, readiness is unavailable.
	var profile := active_profile(person_id)
	if profile == null or profile.service_type != PROFESSIONAL:
		return false
	if profile.service_status != STATUS_ACTIVE_PROFESSIONAL or profile.active_training_id >= 0:
		return false
	if not _transition(profile, STATUS_ON_LEAVE, "leave_started"):
		return false
	_history(profile, "leave_started", {}, {})
	soldier_leave_started.emit(person_id)
	state_changed.emit()
	return true


func end_leave(person_id: int) -> bool:
	var profile := active_profile(person_id)
	if profile == null or profile.service_status != STATUS_ON_LEAVE:
		return false
	var target := STATUS_ACTIVE_PROFESSIONAL if profile.service_type == PROFESSIONAL \
		else STATUS_ACTIVE_MILITIA
	if not _transition(profile, target, "leave_completed"):
		return false
	_history(profile, "leave_completed", {}, {})
	soldier_leave_completed.emit(person_id)
	state_changed.emit()
	return true


func set_temporarily_unavailable(person_id: int, unavailable: bool = true) -> bool:
	var profile := active_profile(person_id)
	if profile == null:
		return false
	if unavailable:
		if profile.active_training_id >= 0:
			return false
		if profile.service_status == STATUS_TEMPORARILY_UNAVAILABLE:
			return true
		if profile.service_status != STATUS_ACTIVE_PROFESSIONAL \
				and profile.service_status != STATUS_ACTIVE_MILITIA \
				and profile.service_status != STATUS_ON_LEAVE:
			return false
		if not _transition(profile, STATUS_TEMPORARILY_UNAVAILABLE, "temporarily_unavailable"):
			return false
		_history(profile, "temporarily_unavailable", {}, {})
	else:
		if profile.service_status != STATUS_TEMPORARILY_UNAVAILABLE:
			return false
		var target := STATUS_ACTIVE_PROFESSIONAL if profile.service_type == PROFESSIONAL \
			else STATUS_ACTIVE_MILITIA
		if not _transition(profile, target, "available_again"):
			return false
		_history(profile, "available_again", {}, {})
	state_changed.emit()
	return true


func promote(person_id: int) -> Dictionary:
	## Promotion raises rank (and wage); it never creates a person or a second profile.
	var profile := active_profile(person_id)
	if profile == null or profile.service_type != PROFESSIONAL:
		return {"ok": false, "reason": "not_active_professional", "rank_index": -1}
	var next_rank := profile.rank_index + 1
	if next_rank >= policy.rank_wage_multipliers.size():
		return {"ok": false, "reason": "max_rank", "rank_index": profile.rank_index}
	var index := next_rank - 1
	var need_experience := float(policy.promotion_experience[min(index, policy.promotion_experience.size() - 1)])
	var need_leadership := float(policy.promotion_leadership[min(index, policy.promotion_leadership.size() - 1)])
	var need_discipline := float(policy.promotion_discipline[min(index, policy.promotion_discipline.size() - 1)])
	if profile.military_attr("military_experience") < need_experience \
			or profile.military_attr("leadership") < need_leadership \
			or profile.military_attr("discipline") < need_discipline:
		return {"ok": false, "reason": "requirements", "rank_index": profile.rank_index}
	profile.rank_index = next_rank
	_history(profile, "promoted", {}, {"rank_index": next_rank, "wage": wage_for(profile)})
	state_changed.emit()
	return {"ok": true, "reason": "", "rank_index": next_rank}


func wage_for(profile: SoldierServiceProfile) -> int:
	## Professional wage per season: base * rank multiplier * leave factor.
	if profile == null or profile.service_type != PROFESSIONAL or policy == null:
		return 0
	var multiplier := 1.0
	if policy.rank_wage_multipliers.size() > 0:
		var index := clampi(profile.rank_index, 0, policy.rank_wage_multipliers.size() - 1)
		multiplier = float(policy.rank_wage_multipliers[index])
	if profile.service_status == STATUS_ON_LEAVE:
		multiplier *= policy.leave_wage_factor
	return roundi(float(policy.professional_wage) * multiplier)


# ------------------------------------------------------------------ roles

func role_eligibility(person_id: int, role_id: StringName) -> Dictionary:
	var profile := active_profile(person_id)
	var role: SoldierRoleDefinition = roles.get(role_id)
	if profile == null:
		return {"eligible": false, "missing": ["profile"], "suitability": 0.0}
	if role == null:
		return {"eligible": false, "missing": ["role"], "suitability": 0.0}
	var person: PersonData = society.persons.get(person_id)
	var summary := equipment.loadout_summary(person_id)
	return SoldierRules.evaluate_role(profile, person, role, summary, policy)


func assign_role(person_id: int, role_id: StringName) -> Dictionary:
	## Validated role assignment; eligibility explains every missing requirement.
	var profile := active_profile(person_id)
	if profile == null:
		return {"ok": false, "reason": "not_in_service", "missing": [], "suitability": 0.0}
	var eligibility := role_eligibility(person_id, role_id)
	if not bool(eligibility["eligible"]):
		var reason := "unknown_role" if eligibility["missing"].has("role") else "ineligible"
		return {"ok": false, "reason": reason, "missing": eligibility["missing"],
			"suitability": float(eligibility["suitability"])}
	var old_role := profile.assigned_role_id
	if old_role == role_id:
		return {"ok": true, "reason": "", "missing": [], "suitability": float(eligibility["suitability"])}
	profile.assigned_role_id = role_id
	_history(profile, "role_changed", {}, {
		"old_role_id": String(old_role), "new_role_id": String(role_id),
	})
	soldier_role_changed.emit(person_id, old_role, role_id)
	_recompute_readiness(profile)
	state_changed.emit()
	return {"ok": true, "reason": "", "missing": [], "suitability": float(eligibility["suitability"])}


# ------------------------------------------------------------------ training

func start_training(person_id: int, program_id: StringName) -> Dictionary:
	## Starts a training session; the government cost is paid to the external trader once.
	var profile := active_profile(person_id)
	if profile == null:
		return {"ok": false, "reason": "not_in_service", "session_id": -1}
	if profile.service_status != STATUS_ACTIVE_PROFESSIONAL \
			and profile.service_status != STATUS_ACTIVE_MILITIA:
		return {"ok": false, "reason": "not_available", "session_id": -1}
	if profile.active_training_id >= 0:
		return {"ok": false, "reason": "already_training", "session_id": -1}
	var program: TrainingProgram = programs.get(program_id)
	if program == null:
		return {"ok": false, "reason": "unknown_program", "session_id": -1}
	if not program.eligible_service_types.is_empty() \
			and not program.eligible_service_types.has(profile.service_type):
		return {"ok": false, "reason": "service_type_not_eligible", "session_id": -1}
	if profile.fatigue() > policy.training_max_fatigue:
		return {"ok": false, "reason": "too_fatigued", "session_id": -1}
	if program.cost > 0:
		if society.treasury.balance("treasury") < program.cost:
			return {"ok": false, "reason": "insufficient_funds", "session_id": -1}
		if not society.treasury.transfer("treasury", "trader", program.cost, "training_cost"):
			return {"ok": false, "reason": "insufficient_funds", "session_id": -1}
	var session := TrainingSession.new()
	session.session_id = next_session_id
	next_session_id += 1
	session.person_id = person_id
	session.profile_id = profile.service_profile_id
	session.program_id = program_id
	session.status = TrainingSession.IN_PROGRESS
	session.duration_seconds = program.duration_seconds
	session.elapsed_seconds = 0.0
	session.cost_paid = program.cost
	session.started_at = _label()
	sessions[session.session_id] = session
	profile.active_training_id = session.session_id
	profile.training_state = &"IN_TRAINING"
	profile.condition["fatigue"] = clampf(profile.fatigue() + program.fatigue_change, 0.0, 100.0)
	_history(profile, "training_started", {}, {"program_id": String(program_id), "cost": program.cost})
	soldier_training_started.emit(person_id, program_id)
	_recompute_readiness(profile)
	state_changed.emit()
	return {"ok": true, "reason": "", "session_id": session.session_id}


func pause_training(session_id: int) -> bool:
	var session: TrainingSession = sessions.get(session_id)
	if session == null or session.status != TrainingSession.IN_PROGRESS:
		return false
	session.status = TrainingSession.PAUSED
	var profile: SoldierServiceProfile = profiles.get(session.profile_id)
	if profile != null and profile.active_training_id == session_id:
		profile.training_state = &"PAUSED"
	state_changed.emit()
	return true


func resume_training(session_id: int) -> bool:
	var session: TrainingSession = sessions.get(session_id)
	if session == null or session.status != TrainingSession.PAUSED:
		return false
	session.status = TrainingSession.IN_PROGRESS
	var profile: SoldierServiceProfile = profiles.get(session.profile_id)
	if profile != null and profile.active_training_id == session_id:
		profile.training_state = &"IN_TRAINING"
	state_changed.emit()
	return true


func cancel_training(session_id: int) -> bool:
	var session: TrainingSession = sessions.get(session_id)
	if session == null or not session.is_active():
		return false
	session.status = TrainingSession.CANCELLED
	session.completed_at = _label()
	var profile: SoldierServiceProfile = profiles.get(session.profile_id)
	if profile != null:
		if profile.active_training_id == session_id:
			profile.active_training_id = -1
			profile.training_state = &"IDLE"
		_history(profile, "training_cancelled", {}, {"program_id": String(session.program_id)})
		_recompute_readiness(profile)
	state_changed.emit()
	return true


func advance(delta_seconds: float) -> void:
	## Simulation-time progress for training, production and repair. Paused time passes 0.
	if delta_seconds <= 0.0:
		return
	equipment.advance(delta_seconds)
	var changed := false
	for session in sessions.values():
		if session.status != TrainingSession.IN_PROGRESS:
			continue
		session.elapsed_seconds += delta_seconds
		var program: TrainingProgram = programs.get(session.program_id)
		if program == null:
			session.status = TrainingSession.CANCELLED
			changed = true
			continue
		if session.elapsed_seconds >= program.duration_seconds:
			session.elapsed_seconds = program.duration_seconds
			_complete_training(session)
			changed = true
	if changed:
		state_changed.emit()


func _complete_training(session: TrainingSession) -> void:
	## Applies training rewards exactly once (idempotent across repeated advance/load).
	if session.applied:
		return
	session.applied = true
	session.status = TrainingSession.COMPLETED
	session.completed_at = _label()
	var profile: SoldierServiceProfile = profiles.get(session.profile_id)
	var program: TrainingProgram = programs.get(session.program_id)
	if profile == null or program == null:
		return
	if profile.active_training_id == session.session_id:
		profile.active_training_id = -1
		profile.training_state = &"IDLE"
	for skill_id in program.skill_targets:
		add_skill_xp(profile, StringName(skill_id), float(program.skill_targets[skill_id]))
	profile.military["discipline"] = clampf(profile.military_attr("discipline") + program.discipline_gain, 0.0, 100.0)
	profile.military["military_experience"] = clampf(
		profile.military_attr("military_experience") + program.experience_gain, 0.0, 100.0)
	_history(profile, "training_completed", {}, {
		"program_id": String(session.program_id), "session_id": session.session_id,
	})
	soldier_training_completed.emit(profile.person_id, session.program_id)
	_recompute_readiness(profile)


# ------------------------------------------------------------------ equipment bridge

func assign_equipment(person_id: int, instance_id: int, slot: StringName = &"") -> bool:
	## Issues one stored item to an active soldier. Government items are issued freely;
	## privately owned items only to active militia with owner authorization.
	var profile := active_profile(person_id)
	if profile == null:
		return false
	if profile.service_status != STATUS_ACTIVE_PROFESSIONAL \
			and profile.service_status != STATUS_ACTIVE_MILITIA:
		return false
	var inst: EquipmentInstance = equipment.get_instance(instance_id)
	if inst == null:
		return false
	var allow_private := profile.service_type == MILITIA
	if not equipment.assign_item(person_id, instance_id, slot, allow_private):
		return false
	profile.loadout_id = int(equipment.loadout_by_person.get(person_id, -1))
	_history(profile, "equipment_assigned", {"instance_id": instance_id}, {
		"slot": String(inst.equipped_slot), "definition_id": String(inst.definition_id),
	})
	_recompute_readiness(profile)
	state_changed.emit()
	return true


func unassign_equipment(person_id: int, slot: StringName) -> bool:
	var profile := active_profile(person_id)
	if profile == null:
		return false
	var loadout := equipment.get_loadout(person_id)
	if loadout == null or not loadout.assigned_instances.has(slot):
		return false
	var instance_id := int(loadout.assigned_instances[slot])
	if not equipment.unassign_item(person_id, slot):
		return false
	_history(profile, "equipment_returned", {"instance_id": instance_id}, {"slot": String(slot)})
	_recompute_readiness(profile)
	state_changed.emit()
	return true


func apply_template(person_id: int, template_id: StringName, confirm: bool = false) -> Dictionary:
	## Preview (confirm = false) or apply (confirm = true) a government equipment template.
	var profile := active_profile(person_id)
	if profile == null:
		return {"ok": false, "applied": false, "requires_confirmation": false, "reason": "not_in_service",
			"changes": [], "missing": [], "template_id": template_id}
	var result := equipment.apply_template(person_id, template_id, confirm)
	if bool(result.get("applied", false)):
		profile.loadout_id = int(equipment.loadout_by_person.get(person_id, -1))
		_history(profile, "template_applied", {"template_id": String(template_id)}, {
			"changes": result.get("changes", []).size(), "missing": result.get("missing", []).size(),
		})
		_recompute_readiness(profile)
		state_changed.emit()
	return result


func performance(person_id: int) -> Dictionary:
	## Derived performance values, recalculated on demand and never stored.
	var profile := active_profile(person_id)
	if profile == null:
		return {}
	var person: PersonData = society.persons.get(person_id)
	var summary := equipment.loadout_summary(person_id)
	var role: SoldierRoleDefinition = roles.get(profile.assigned_role_id)
	return SoldierPerformanceCalculator.compute(person, profile, summary, role, policy)


func soldier_summary(person_id: int) -> Dictionary:
	var profile := active_profile(person_id)
	if profile == null:
		return {}
	var person: PersonData = society.persons.get(person_id)
	var perf := performance(person_id)
	var summary := equipment.loadout_summary(person_id)
	return {
		"person_id": person_id,
		"name": person.name if person != null else "",
		"service_type": profile.service_type,
		"service_status": profile.service_status,
		"role_id": profile.assigned_role_id,
		"readiness_state": profile.readiness_state,
		"morale": profile.morale(),
		"fatigue": profile.fatigue(),
		"wage": wage_for(profile),
		"rank_index": profile.rank_index,
		"unpaid_wages": profile.unpaid_wages,
		"seasons_served": profile.seasons_served,
		"equipment_count": int(summary.get("assigned_count", 0)),
		"power": float(perf.get("power", 0.0)),
	}


func set_simulation_mode(person_id: int, mode: StringName) -> bool:
	## Near and distant simulation share identity and state; only update frequency differs.
	var profile := active_profile(person_id)
	if profile == null:
		return false
	if mode != NEAR_SIMULATION and mode != DISTANT_SIMULATION:
		return false
	profile.simulation_mode = mode
	_history(profile, "simulation_mode_changed", {}, {"mode": String(mode)})
	state_changed.emit()
	return true


# ------------------------------------------------------------------ season integration

func pay_season_wages(treasury: Treasury, summary: Dictionary) -> int:
	## Called by the Society season settlement: pays professional wages through the ledger.
	if policy == null or society == null:
		return 0
	var label := treasury.season_label
	var paid_total := 0
	for profile in profiles.values():
		if profile.service_type != PROFESSIONAL or not profile.is_active():
			continue
		if label != "" and profile.last_paid_season == label:
			continue
		profile.last_paid_season = label
		var wage := wage_for(profile)
		if wage <= 0:
			continue
		var person: PersonData = society.persons.get(profile.person_id)
		var household: HouseholdData = society.household_of(person) if person != null else null
		if household == null:
			profile.unpaid_wages += wage
			_history(profile, "wage_unpaid", {}, {"amount": wage, "reason": "no_household"})
			summary["unpaid_soldier_wages"] = int(summary.get("unpaid_soldier_wages", 0)) + wage
			continue
		var account := "house_%d" % household.id
		if treasury.transfer("treasury", account, wage, "soldier_wage"):
			paid_total += wage
			summary["soldier_wages"] = int(summary.get("soldier_wages", 0)) + wage
		else:
			profile.unpaid_wages += wage
			_history(profile, "wage_unpaid", {}, {"amount": wage, "reason": "treasury_empty"})
			summary["unpaid_soldier_wages"] = int(summary.get("unpaid_soldier_wages", 0)) + wage
		if profile.unpaid_wages > 0 and treasury.balance("treasury") > 0:
			var arrears := mini(profile.unpaid_wages, treasury.balance("treasury"))
			if arrears > 0 and treasury.transfer("treasury", account, arrears, "soldier_wage_arrears"):
				profile.unpaid_wages -= arrears
				paid_total += arrears
				summary["soldier_wage_arrears"] = int(summary.get("soldier_wage_arrears", 0)) + arrears
				_history(profile, "wage_arrears_paid", {}, {"amount": arrears})
	return paid_total


func process_season(season_name: String, year: int, summary) -> void:
	## Called once per settled season: experience, skills, morale, fatigue, readiness and wear.
	if society == null or policy == null:
		return
	var label := "%d %s" % [year, season_name]
	var processed := 0
	for profile in profiles.values():
		if not profile.is_active():
			continue
		if profile.last_processed_season == label:
			continue
		profile.last_processed_season = label
		profile.seasons_served += 1
		processed += 1
		_season_progression(profile)
		_season_condition(profile)
		_recompute_readiness(profile)
	var worn := equipment.apply_season_wear()
	if summary != null:
		summary["soldiers_active"] = active_count()
		summary["soldier_items_worn"] = worn
	if processed > 0:
		state_changed.emit()


func _season_progression(profile: SoldierServiceProfile) -> void:
	profile.military["military_experience"] = clampf(
		profile.military_attr("military_experience") + policy.experience_per_season, 0.0, 100.0)
	var xp_table: Dictionary = policy.professional_skill_xp if profile.service_type == PROFESSIONAL \
		else policy.militia_skill_xp
	for skill_id in xp_table:
		add_skill_xp(profile, StringName(skill_id), float(xp_table[skill_id]))
	var discipline_skill := float(SoldierRules.skill_level(profile, &"discipline_training"))
	profile.military["discipline"] = clampf(profile.military_attr("discipline")
		+ policy.discipline_per_season * (1.0 + 0.1 * discipline_skill), 0.0, 100.0)
	var reliability := profile.military_attr("service_reliability")
	if profile.unpaid_wages > 0:
		reliability -= 2.0
	else:
		reliability += policy.reliability_gain_per_season
	profile.military["service_reliability"] = clampf(reliability, 0.0, 100.0)
	var coordination_skill := float(SoldierRules.skill_level(profile, &"group_coordination"))
	profile.military["cohesion_affinity"] = clampf(profile.military_attr("cohesion_affinity")
		+ policy.cohesion_gain_per_season * (1.0 + 0.1 * coordination_skill), 0.0, 100.0)
	var leadership_skill := float(SoldierRules.skill_level(profile, &"leadership"))
	profile.military["leadership"] = clampf(profile.military_attr("leadership")
		+ policy.leadership_gain_per_season * (1.0 + 0.1 * leadership_skill), 0.0, 100.0)
	var conditioning := float(SoldierRules.skill_level(profile, &"physical_conditioning"))
	profile.military["stress_resilience"] = clampf(profile.military_attr("stress_resilience")
		+ policy.stress_resilience_gain_per_season * (1.0 + 0.05 * conditioning), 0.0, 100.0)


func _season_condition(profile: SoldierServiceProfile) -> void:
	if profile.active_training_id < 0:
		profile.condition["fatigue"] = maxf(0.0, profile.fatigue() - policy.fatigue_recovery_per_season)
	var stress := float(profile.condition.get("stress", 0.0))
	if profile.unpaid_wages > 0:
		stress += 10.0
	else:
		stress = maxf(0.0, stress - 5.0)
	profile.condition["stress"] = clampf(stress, 0.0, 100.0)
	var target := policy.morale_baseline
	if profile.unpaid_wages > 0:
		target -= 20.0
	var summary := equipment.loadout_summary(profile.person_id)
	var role: SoldierRoleDefinition = roles.get(profile.assigned_role_id)
	if SoldierRules.has_missing_role_equipment(profile, summary, role):
		target -= 10.0
	elif int(summary.get("assigned_count", 0)) > 0:
		if float(summary.get("condition_ratio", 1.0)) < 0.4:
			target -= 10.0
		else:
			target += 5.0
	var fatigue := profile.fatigue()
	if fatigue > 70.0:
		target -= 10.0
	elif fatigue < 40.0:
		target += 3.0
	var person: PersonData = society.persons.get(profile.person_id)
	var household: HouseholdData = society.household_of(person) if person != null else null
	if household != null and float(household.stock.get("food", 0.0)) < society.reserve_food(household) - 0.001:
		target -= 8.0
	target = clampf(target, 0.0, 100.0)
	profile.condition["morale"] = clampf(move_toward(profile.morale(), target, policy.morale_recovery_per_season), 0.0, 100.0)
	profile.morale_state = SoldierRules.morale_state(profile.morale())


func _settle_unpaid_wages(profile: SoldierServiceProfile, person: PersonData) -> int:
	## Partial or full arrears settlement through the ledger; never creates coins.
	if profile.unpaid_wages <= 0 or person == null:
		return 0
	var household: HouseholdData = society.household_of(person)
	if household == null:
		return 0
	var pay := mini(profile.unpaid_wages, society.treasury.balance("treasury"))
	if pay <= 0:
		return 0
	if not society.treasury.transfer("treasury", "house_%d" % household.id, pay, "soldier_wage_arrears"):
		return 0
	profile.unpaid_wages -= pay
	_history(profile, "wage_arrears_paid", {}, {"amount": pay})
	return pay


func _settle_militia_compensation(profile: SoldierServiceProfile, person: PersonData) -> int:
	## Compensation for militia service: seasons served * policy rate, paid once.
	if profile.compensation_settled:
		return 0
	profile.compensation_settled = true
	var owed := profile.seasons_served * policy.militia_compensation_per_season
	if owed <= 0:
		return 0
	var paid := 0
	var household: HouseholdData = society.household_of(person) if person != null else null
	if household != null:
		var pay := mini(owed, society.treasury.balance("treasury"))
		if pay > 0 and society.treasury.transfer("treasury", "house_%d" % household.id, pay, "militia_compensation"):
			paid = pay
	profile.unpaid_compensation += owed - paid
	if paid > 0:
		_history(profile, "militia_compensation_paid", {}, {"amount": paid, "owed": owed})
	return paid


# ------------------------------------------------------------------ society event hooks

func on_person_died(person_id: int) -> void:
	## Society remains authoritative for death; the Soldier System only closes active service.
	var profile := active_profile(person_id)
	if profile == null:
		active_by_person.erase(person_id)
		return
	if profile.active_training_id >= 0:
		_cancel_training_silent(profile)
	_release_soldier_equipment(profile)
	var person: PersonData = society.persons.get(person_id)
	if profile.service_type == PROFESSIONAL:
		_settle_unpaid_wages(profile, person)
	else:
		_settle_militia_compensation(profile, person)
	if _transition(profile, STATUS_DIED, "died"):
		profile.service_end_date = _label()
	active_by_person.erase(person_id)
	_history(profile, "died", {}, {"service_type": String(profile.service_type)})
	soldier_died.emit(person_id)
	state_changed.emit()


func on_person_departed(person_id: int) -> void:
	## Household departure: service ends without a second death record or duplication.
	var profile := active_profile(person_id)
	if profile == null:
		active_by_person.erase(person_id)
		return
	if profile.active_training_id >= 0:
		_cancel_training_silent(profile)
	_release_soldier_equipment(profile)
	var new_status := STATUS_DISCHARGED if profile.service_type == PROFESSIONAL else STATUS_DEMOBILIZED
	if _transition(profile, new_status, "departed"):
		profile.service_end_date = _label()
	active_by_person.erase(person_id)
	_history(profile, "service_ended", {}, {
		"service_type": String(profile.service_type), "reason": "departed",
	})
	soldier_service_ended.emit(person_id, profile.service_type, "departed")
	state_changed.emit()


# ------------------------------------------------------------------ save / load

func to_dict() -> Dictionary:
	var profile_list: Array = []
	for profile in profiles.values():
		var skill_map: Dictionary = {}
		for skill_id in profile.skills:
			var record: Dictionary = profile.skills[skill_id]
			skill_map[String(skill_id)] = {"level": int(record.get("level", 0)), "xp": float(record.get("xp", 0.0))}
		var combat_map: Dictionary = {}
		for skill_id in profile.combat_skills:
			combat_map[String(skill_id)] = float(profile.combat_skills[skill_id])
		profile_list.append({
			"service_profile_id": profile.service_profile_id,
			"person_id": profile.person_id,
			"service_type": String(profile.service_type),
			"service_status": String(profile.service_status),
			"recruitment_date": profile.recruitment_date,
			"service_start_date": profile.service_start_date,
			"service_end_date": profile.service_end_date,
			"rank_index": profile.rank_index,
			"assigned_role_id": String(profile.assigned_role_id),
			"unit_id": profile.unit_id,
			"commander_person_id": profile.commander_person_id,
			"training_state": String(profile.training_state),
			"morale_state": String(profile.morale_state),
			"readiness_state": String(profile.readiness_state),
			"military": profile.military.duplicate(true),
			"condition": profile.condition.duplicate(true),
			"skills": skill_map,
			"combat_skills": combat_map,
			"seasons_served": profile.seasons_served,
			"unpaid_wages": profile.unpaid_wages,
			"unpaid_compensation": profile.unpaid_compensation,
			"compensation_settled": profile.compensation_settled,
			"civilian_job_id": String(profile.civilian_job_id),
			"loadout_id": profile.loadout_id,
			"active_training_id": profile.active_training_id,
			"last_processed_season": profile.last_processed_season,
			"last_paid_season": profile.last_paid_season,
			"simulation_mode": String(profile.simulation_mode),
			"history": profile.history.duplicate(true),
		})
	var active_map: Dictionary = {}
	for person_id in active_by_person:
		active_map[str(person_id)] = int(active_by_person[person_id])
	var session_list: Array = []
	for session in sessions.values():
		session_list.append({
			"session_id": session.session_id,
			"person_id": session.person_id,
			"profile_id": session.profile_id,
			"program_id": String(session.program_id),
			"status": String(session.status),
			"elapsed_seconds": session.elapsed_seconds,
			"duration_seconds": session.duration_seconds,
			"cost_paid": session.cost_paid,
			"applied": session.applied,
			"started_at": session.started_at,
			"completed_at": session.completed_at,
		})
	return {
		"profiles": profile_list,
		"active_by_person": active_map,
		"sessions": session_list,
		"next_profile_id": next_profile_id,
		"next_session_id": next_session_id,
		"next_history_id": next_history_id,
		"equipment": equipment.to_dict(),
		"rng_state": str(rng.state),
	}


func from_dict(data: Dictionary) -> void:
	_reset_state()
	if society == null:
		return
	if policy == null:
		policy = load(POLICY_PATH) as ServicePolicy
		if policy == null:
			policy = ServicePolicy.new()
	if skills.is_empty():
		_load_catalog()
	equipment.society = society
	equipment.bind_economy(society.treasury, society.market)
	equipment.from_dict(data.get("equipment", {}))
	for raw in data.get("profiles", []):
		var profile := SoldierServiceProfile.new()
		profile.service_profile_id = int(raw["service_profile_id"])
		profile.person_id = int(raw.get("person_id", 0))
		profile.service_type = StringName(str(raw.get("service_type", "")))
		profile.service_status = StringName(str(raw.get("service_status", "")))
		profile.recruitment_date = str(raw.get("recruitment_date", ""))
		profile.service_start_date = str(raw.get("service_start_date", ""))
		profile.service_end_date = str(raw.get("service_end_date", ""))
		profile.rank_index = int(raw.get("rank_index", 0))
		profile.assigned_role_id = StringName(str(raw.get("assigned_role_id", "")))
		profile.unit_id = int(raw.get("unit_id", -1))
		profile.commander_person_id = int(raw.get("commander_person_id", -1))
		profile.training_state = StringName(str(raw.get("training_state", "IDLE")))
		profile.morale_state = StringName(str(raw.get("morale_state", "STEADY")))
		profile.readiness_state = StringName(str(raw.get("readiness_state", "UNAVAILABLE")))
		var military: Dictionary = {}
		for key in raw.get("military", {}):
			military[str(key)] = float(raw["military"][key])
		profile.military = military
		var condition: Dictionary = {}
		for key in raw.get("condition", {}):
			condition[str(key)] = float(raw["condition"][key])
		profile.condition = condition
		var skill_map: Dictionary = {}
		for skill_id in raw.get("skills", {}):
			var record: Dictionary = raw["skills"][skill_id]
			skill_map[StringName(str(skill_id))] = {
				"level": int(record.get("level", 0)), "xp": float(record.get("xp", 0.0)),
			}
		profile.skills = skill_map
		var combat_skills: Dictionary = {}
		for skill_id in raw.get("combat_skills", {}):
			combat_skills[StringName(str(skill_id))] = float(raw["combat_skills"][skill_id])
		profile.combat_skills = combat_skills
		profile.seasons_served = int(raw.get("seasons_served", 0))
		profile.unpaid_wages = int(raw.get("unpaid_wages", 0))
		profile.unpaid_compensation = int(raw.get("unpaid_compensation", 0))
		profile.compensation_settled = bool(raw.get("compensation_settled", false))
		profile.civilian_job_id = StringName(str(raw.get("civilian_job_id", "")))
		profile.loadout_id = int(raw.get("loadout_id", -1))
		profile.active_training_id = int(raw.get("active_training_id", -1))
		profile.last_processed_season = str(raw.get("last_processed_season", ""))
		profile.last_paid_season = str(raw.get("last_paid_season", ""))
		profile.simulation_mode = StringName(str(raw.get("simulation_mode", "NEAR")))
		var history: Array[Dictionary] = []
		for entry in raw.get("history", []):
			var copy: Dictionary = {}
			for key in entry:
				copy[str(key)] = entry[key]
			copy["event_id"] = int(copy.get("event_id", 0))
			copy["person_id"] = int(copy.get("person_id", 0))
			history.append(copy)
		profile.history = history
		profiles[profile.service_profile_id] = profile
	for person_key in data.get("active_by_person", {}):
		active_by_person[int(person_key)] = int(data["active_by_person"][person_key])
	for raw in data.get("sessions", []):
		var session := TrainingSession.new()
		session.session_id = int(raw["session_id"])
		session.person_id = int(raw.get("person_id", 0))
		session.profile_id = int(raw.get("profile_id", 0))
		session.program_id = StringName(str(raw.get("program_id", "")))
		session.status = StringName(str(raw.get("status", "SCHEDULED")))
		session.elapsed_seconds = float(raw.get("elapsed_seconds", 0.0))
		session.duration_seconds = float(raw.get("duration_seconds", 0.0))
		session.cost_paid = int(raw.get("cost_paid", 0))
		session.applied = bool(raw.get("applied", false))
		session.started_at = str(raw.get("started_at", ""))
		session.completed_at = str(raw.get("completed_at", ""))
		sessions[session.session_id] = session
	next_profile_id = int(data.get("next_profile_id", 1))
	next_session_id = int(data.get("next_session_id", 1))
	next_history_id = int(data.get("next_history_id", 1))
	var saved_state := int(str(data.get("rng_state", "0")))
	if saved_state != 0:
		rng.state = saved_state
	society.attach_military(self)
	state_changed.emit()
