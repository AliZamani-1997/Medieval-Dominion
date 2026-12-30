class_name TrainingManager
extends Node
## Character Behaviour System §6 (S11): military training at the guard building.
## Guard building levels set the places, skill cap and cost per trainee per season; a course
## lasts one season, gives 20 x (0.5 + intellect/100) x (1 - skill/cap) and never passes the
## building cap; training above skill 30 needs an instructor with a higher skill; unused
## skills fade after four idle seasons; an optional drill day gives all militia +3 skill for
## -0.2 work share; children and youths are never trained. Trainees keep half work share.

const COURSE_DIR := "res://resources/military/combat/courses"
const BUILDING_DIR := "res://resources/military/combat/guard_buildings"
const INSTRUCTOR_THRESHOLD := 30.0
const IDLE_SEASONS_BEFORE_DECAY := 4
const DECAY_PER_SEASON := 2.0
const MIN_PEAK_FRACTION := 0.5
const TRAINEE_WORK_FACTOR := 0.5
const DRILL_WORK_SHARE_LOSS := 0.2
const DRILL_GAIN := 3.0
const MAX_SKILL := 100.0
const MIN_TRAINEE_AGE := 18
const LEDGER_REASON := "guard_training"
const MAX_RECORDS := 200
const DRILL_SKILLS: Array[StringName] = [&"melee", &"archery", &"defence"]

var society: PopulationManager
var military: MilitaryManager
var courses: Dictionary = {}       # StringName -> TrainingCourse
var buildings: Dictionary = {}     # int level -> GuardBuilding
var guard_level: int = 1
## person_id -> {"course_id": StringName, "skill_id": StringName, "started": String}
var enrollments: Dictionary = {}
var records: Array[Dictionary] = []
## Combat skills used this season (person_id -> {skill_id: true}); never idle-faded.
var used: Dictionary = {}
## Optional policy: every season all militia gain +3 skill and lose 0.2 work share.
var drill_day: bool = false
var last_processed_season: String = ""


# ------------------------------------------------------------------ setup

func setup(society_ref: PopulationManager, military_ref: MilitaryManager) -> void:
	society = society_ref
	military = military_ref
	_load_catalog()


func _load_catalog() -> void:
	courses.clear()
	buildings.clear()
	for path in _tres_paths(COURSE_DIR):
		var course := load(path) as TrainingCourse
		if course != null:
			courses[course.id] = course
	for path in _tres_paths(BUILDING_DIR):
		var building := load(path) as GuardBuilding
		if building != null:
			buildings[building.level] = building
	if not buildings.has(guard_level):
		var lowest := 99
		for level in buildings:
			lowest = mini(lowest, int(level))
		if lowest < 99:
			guard_level = lowest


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


# ------------------------------------------------------------------ building and courses

func building() -> GuardBuilding:
	var result: GuardBuilding = buildings.get(guard_level)
	if result == null and not buildings.is_empty():
		var lowest := 99
		for level in buildings:
			lowest = mini(lowest, int(level))
		result = buildings[lowest]
	return result


func set_guard_level(level: int) -> bool:
	if not buildings.has(level):
		return false
	guard_level = level
	return true


func places() -> int:
	var b := building()
	return b.places if b != null else 0


func skill_cap() -> float:
	var b := building()
	return b.skill_cap if b != null else 0.0


func cost_per_trainee() -> int:
	var b := building()
	return b.cost_per_trainee if b != null else 0


func course(course_id: StringName) -> TrainingCourse:
	return courses.get(course_id)


func enrolled(person_id: int) -> bool:
	return enrollments.has(person_id)


func enrollment_count() -> int:
	return enrollments.size()


func course_of(person_id: int) -> TrainingCourse:
	if not enrollments.has(person_id):
		return null
	return courses.get((enrollments[person_id] as Dictionary).get("course_id", &""))


func skill(person_id: int, skill_id: StringName) -> float:
	var person: PersonData = society.persons.get(person_id) if society != null else null
	if person == null:
		return 0.0
	return float(person.combat_skills.get(skill_id, 0.0))


func has_instructor(trainee_id: int, skill_id: StringName) -> bool:
	## True when another living adult has a higher skill in the course's skill (§6).
	if society == null:
		return false
	var trainee: PersonData = society.persons.get(trainee_id)
	if trainee == null:
		return false
	var trainee_skill := float(trainee.combat_skills.get(skill_id, 0.0))
	for person in society.persons.values():
		if person.id == trainee_id or not person.alive or person.departed or person.age < MIN_TRAINEE_AGE:
			continue
		if float(person.combat_skills.get(skill_id, 0.0)) > trainee_skill + 0.0001:
			return true
	return false


# ------------------------------------------------------------------ enrolment

func can_enroll(person_id: int, course_id: StringName) -> Dictionary:
	var result := {"ok": false, "reason": ""}
	if society == null:
		result["reason"] = "not_setup"
		return result
	var person: PersonData = society.persons.get(person_id)
	if person == null or not person.alive or person.departed:
		result["reason"] = "invalid_person"
		return result
	if person.age < MIN_TRAINEE_AGE:
		result["reason"] = "too_young"
		return result
	var selected := course(course_id)
	if selected == null:
		result["reason"] = "unknown_course"
		return result
	if enrollments.has(person_id):
		result["reason"] = "already_enrolled"
		return result
	if enrollments.size() >= places():
		result["reason"] = "full"
		return result
	if society.treasury.balance("treasury") < cost_per_trainee():
		result["reason"] = "insufficient_funds"
		return result
	result["ok"] = true
	return result


func enroll(person_id: int, course_id: StringName) -> Dictionary:
	## Enrols one trainee for the coming season; the season's cost is paid to the trader once.
	var check := can_enroll(person_id, course_id)
	if not bool(check.get("ok", false)):
		return check
	var cost := cost_per_trainee()
	if cost > 0 and not society.treasury.transfer("treasury", "trader", cost, LEDGER_REASON):
		return {"ok": false, "reason": "insufficient_funds"}
	var selected := course(course_id)
	enrollments[person_id] = {"course_id": course_id, "skill_id": selected.skill_id,
		"started": society.treasury.season_label}
	return {"ok": true, "reason": "", "cost": cost, "course_id": course_id, "skill_id": selected.skill_id}


func cancel(person_id: int) -> bool:
	if not enrollments.has(person_id):
		return false
	enrollments.erase(person_id)
	return true


# ------------------------------------------------------------------ work share

func work_factor(person_id: int) -> float:
	## Trainees keep half their work share (§6); a drill day costs every militia 0.2 more.
	var factor := 1.0
	if enrollments.has(person_id):
		factor *= TRAINEE_WORK_FACTOR
	if drill_day and military != null and military.is_militia_active(person_id):
		factor *= 1.0 - DRILL_WORK_SHARE_LOSS
	return factor


func record_use(person_id: int, skill_id: StringName) -> void:
	## Combat use this season keeps a skill from fading.
	if not used.has(person_id):
		used[person_id] = {}
	used[person_id][skill_id] = true


# ------------------------------------------------------------------ season settlement

func on_season_ended(season_name: String, year: int, summary: Dictionary) -> void:
	if society == null:
		return
	var label := "%d %s" % [year, season_name]
	if label == last_processed_season:
		return
	last_processed_season = label
	var trained: Dictionary = {}   # person_id -> {skill_id: true}
	var cap := skill_cap()
	var gains := 0
	var gain_total := 0.0
	var blocked := 0
	var ids: Array = []
	for pid in enrollments:
		ids.append(int(pid))
	ids.sort()
	for pid in ids:
		var record: Dictionary = enrollments[pid]
		var person: PersonData = society.persons.get(pid)
		var selected: TrainingCourse = courses.get(record.get("course_id", &""))
		if person == null or not person.alive or person.departed or selected == null:
			continue
		var skill_id: StringName = selected.skill_id
		var current := float(person.combat_skills.get(skill_id, 0.0))
		var new_value := current
		var block_reason := ""
		if current >= INSTRUCTOR_THRESHOLD and not has_instructor(pid, skill_id):
			block_reason = "no_instructor"
			blocked += 1
		else:
			var gain := CombatRules.course_gain(person.attr("intellect"), current, cap)
			new_value = clampf(minf(cap, current + gain), 0.0, MAX_SKILL)
			var applied := new_value - current
			if applied > 0.0:
				_set_skill(person, skill_id, new_value)
				_apply_course_attributes(person, selected)
				gains += 1
				gain_total += applied
				if not trained.has(pid):
					trained[pid] = {}
				trained[pid][skill_id] = true
		records.append({
			"season": label, "person_id": pid, "course_id": String(selected.id),
			"skill_id": String(skill_id), "gain": new_value - current, "skill": new_value,
			"blocked": block_reason,
		})
	enrollments.clear()
	var drill_gained := 0
	if drill_day and military != null:
		var person_ids: Array = []
		for pid in society.persons:
			person_ids.append(int(pid))
		person_ids.sort()
		for pid in person_ids:
			var person: PersonData = society.persons[pid]
			if person == null or not person.alive or person.departed or not military.is_militia_active(pid):
				continue
			var best_skill: StringName = DRILL_SKILLS[0]
			var best_value := float(person.combat_skills.get(best_skill, 0.0))
			for skill_id in DRILL_SKILLS:
				var value := float(person.combat_skills.get(skill_id, 0.0))
				if value > best_value + 0.0001:
					best_value = value
					best_skill = skill_id
			var new_value := clampf(best_value + DRILL_GAIN, 0.0, MAX_SKILL)
			if new_value > best_value:
				_set_skill(person, best_skill, new_value)
				drill_gained += 1
				if not trained.has(pid):
					trained[pid] = {}
				trained[pid][best_skill] = true
				records.append({
					"season": label, "person_id": pid, "course_id": "drill_day",
					"skill_id": String(best_skill), "gain": new_value - best_value,
					"skill": new_value, "blocked": "",
				})
	_apply_decay(trained)
	used.clear()
	while records.size() > MAX_RECORDS:
		records.remove_at(0)
	if summary != null:
		summary["guard_training"] = gains
		summary["guard_training_gain"] = gain_total
		summary["guard_training_blocked"] = blocked
		summary["drill_day_gain"] = drill_gained


func _set_skill(person: PersonData, skill_id: StringName, value: float) -> void:
	var clamped := clampf(value, 0.0, MAX_SKILL)
	person.combat_skills[skill_id] = clamped
	person.combat_skill_peaks[skill_id] = maxf(float(person.combat_skill_peaks.get(skill_id, 0.0)), clamped)
	if military != null:
		var profile := military.active_profile(person.id)
		if profile != null:
			profile.combat_skills[skill_id] = clamped


func _apply_course_attributes(person: PersonData, selected: TrainingCourse) -> void:
	if selected.attribute_gain > 0 and not selected.choice_attributes.is_empty():
		var best_attr := ""
		var best_value := -1.0
		for attr_key in selected.choice_attributes:
			var value := person.attr(str(attr_key))
			if value > best_value:
				best_value = value
				best_attr = str(attr_key)
		if best_attr != "":
			person.attributes[best_attr] = clampi(roundi(person.attr(best_attr)) + selected.attribute_gain, 0, 100)
	for attr_key in selected.attribute_gains:
		person.attributes[str(attr_key)] = clampi(
			roundi(person.attr(str(attr_key)) + float(selected.attribute_gains[attr_key])), 0, 100)


func _apply_decay(trained: Dictionary) -> void:
	## Unused skills drop 2 per season after 4 idle seasons, never below half their peak (§6).
	var ids: Array = []
	for pid in society.persons:
		ids.append(int(pid))
	ids.sort()
	for pid in ids:
		var person: PersonData = society.persons[pid]
		if person == null or not person.alive or person.departed or person.combat_skills.is_empty():
			continue
		var skill_ids: Array = []
		for skill_id in person.combat_skills:
			skill_ids.append(StringName(str(skill_id)))
		skill_ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
		for skill_id in skill_ids:
			var value := float(person.combat_skills.get(skill_id, 0.0))
			var peak := maxf(float(person.combat_skill_peaks.get(skill_id, value)), value)
			person.combat_skill_peaks[skill_id] = peak
			var was_trained := trained.has(pid) and (trained[pid] as Dictionary).has(skill_id)
			var was_used := used.has(pid) and (used[pid] as Dictionary).has(skill_id)
			if was_trained or was_used:
				person.combat_skill_idle[skill_id] = 0
				continue
			var idle := int(person.combat_skill_idle.get(skill_id, 0)) + 1
			if idle > IDLE_SEASONS_BEFORE_DECAY:
				var floor_value := peak * MIN_PEAK_FRACTION
				value = maxf(floor_value, value - DECAY_PER_SEASON)
				person.combat_skills[skill_id] = clampf(value, 0.0, MAX_SKILL)
				if military != null:
					var profile := military.active_profile(pid)
					if profile != null:
						profile.combat_skills[skill_id] = float(person.combat_skills[skill_id])
			person.combat_skill_idle[skill_id] = idle


# ------------------------------------------------------------------ save / load

func to_dict() -> Dictionary:
	var enrollment_map: Dictionary = {}
	for pid in enrollments:
		var record: Dictionary = enrollments[pid]
		enrollment_map[str(pid)] = {
			"course_id": String(record.get("course_id", "")),
			"skill_id": String(record.get("skill_id", "")),
			"started": str(record.get("started", "")),
		}
	var used_map: Dictionary = {}
	for pid in used:
		var skills: Dictionary = {}
		for skill_id in used[pid]:
			skills[str(skill_id)] = true
		used_map[str(pid)] = skills
	return {
		"guard_level": guard_level, "enrollments": enrollment_map,
		"records": records.duplicate(true), "used": used_map,
		"drill_day": drill_day, "last_processed_season": last_processed_season,
	}


func from_dict(data: Dictionary) -> void:
	if courses.is_empty():
		_load_catalog()
	guard_level = int(data.get("guard_level", 1))
	if not buildings.has(guard_level) and not buildings.is_empty():
		var lowest := 99
		for level in buildings:
			lowest = mini(lowest, int(level))
		guard_level = lowest
	enrollments.clear()
	var raw_enroll: Dictionary = data.get("enrollments", {})
	for key in raw_enroll:
		var raw: Dictionary = raw_enroll[key]
		enrollments[int(key)] = {
			"course_id": StringName(str(raw.get("course_id", ""))),
			"skill_id": StringName(str(raw.get("skill_id", ""))),
			"started": str(raw.get("started", "")),
		}
	records.clear()
	for raw_record in data.get("records", []):
		records.append((raw_record as Dictionary).duplicate(true))
	used.clear()
	var raw_used: Dictionary = data.get("used", {})
	for key in raw_used:
		var skills: Dictionary = {}
		for skill_id in raw_used[key]:
			skills[StringName(str(skill_id))] = true
		used[int(key)] = skills
	drill_day = bool(data.get("drill_day", false))
	last_processed_season = str(data.get("last_processed_season", ""))
