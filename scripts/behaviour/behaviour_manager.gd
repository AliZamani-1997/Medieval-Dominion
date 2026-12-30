class_name BehaviourManager
extends Node
## Character Behaviour System core (docs/rules/Medieval_Dominion_Character_Behaviour_System.md
## §2–§4, §7, §9). Decides what each person does, explains why, walks the data-driven job
## chains and turns lost work time into the work share that production multiplies by.
## Behaviour never creates goods: output is still the Society formula × work share.
## Visuals (clips, activities) never change economic results.

signal activity_reported(report: Dictionary)

const CHAIN_DIR := "res://resources/behaviour/chains/"
const CHAIN_NAMES: Array[String] = ["farmer", "woodcutter", "quarryman", "builder", "guard", "hunter"]
const MAX_REPORTS := 50
## Household food kept back as seed for spring sowing (units).
const SEED_FOOD_MIN := 2.0
## Builder materials needed on site (units of wood).
const BUILDER_WOOD_MIN := 1.0
const MIN_WORK_AGE := 14
const ADULT_AGE := 18
const ELDER_AGE := 55
const FIGHT_MIN_HEALTH := 40.0
const CRAFT_JOB_ORDER: Array[StringName] = [&"farmer", &"woodcutter", &"quarryman"]

var society: PopulationManager
var chains: Dictionary = {}          # job_id -> JobChain
var rng := RandomNumberGenerator.new()
## Visual switch: clips are only written when animations are on; states and work share stay identical.
var animation_enabled: bool = true
var decision_interval: float = BehaviourRules.DECISION_INTERVAL
var reports: Array[Dictionary] = []
var danger: Dictionary = {}          # person_id -> reason (set by animal/combat systems)
var bell: Dictionary = {}            # {"signal": StringName, "started": float, "duration": float}
var decision_updates: int = 0
var _accum: float = 0.0
var _day_key: String = ""
var _schedule_key: String = ""
var _phase_name: String = ""


func setup(society_ref: PopulationManager, seed_value: int = 1) -> void:
	society = society_ref
	rng.seed = seed_value * 7919 + 13
	_accum = 0.0
	_day_key = ""
	_schedule_key = ""
	_phase_name = ""
	_load_chains()


func _load_chains() -> void:
	chains.clear()
	for chain_name in CHAIN_NAMES:
		var chain := load(CHAIN_DIR + chain_name + ".tres") as JobChain
		if chain != null:
			chains[chain.job_id] = chain


# ------------------------------------------------------------------ advance loop

func advance(sim_delta: float, season_seconds: float) -> void:
	## Called every frame with simulation-time delta (0 while paused): energy, lost work time
	## and the 0.5 s decision loop. A schedule-phase change forces an immediate decision.
	if society == null or sim_delta <= 0.0:
		return
	_expire_bell(season_seconds)
	_day_rollover()
	# A phase change (meal, work block, evening, sleep) forces an immediate decision, so the
	# activity is right before energy and lost work time are measured for this frame.
	var phase_name := str(DailySchedule.phase_at(season_seconds)["name"])
	var key := society.schedule_key()
	if phase_name != _phase_name or key != _schedule_key:
		_phase_name = phase_name
		_schedule_key = key
		decide_all(season_seconds)
	_accum += sim_delta
	while _accum >= decision_interval:
		_accum -= decision_interval
		decide_all(season_seconds)
	_update_energy(sim_delta, season_seconds)
	_accumulate_lost_time(sim_delta, season_seconds)


func decide_all(season_seconds: float) -> void:
	if society == null:
		return
	for person in society.persons.values():
		if person.alive and not person.departed:
			decide(person, season_seconds)


func decide(person: PersonData, season_seconds: float) -> Activity:
	## Evaluates the priority layers for one person and applies the winning activity.
	var act := _evaluate(person, season_seconds)
	_apply(person, act)
	decision_updates += 1
	return act


func _apply(person: PersonData, act: Activity) -> void:
	person.current_activity = act.state
	person.activity_reason = act.reason
	person.activity_layer = act.layer_name()
	person.chain_clip = act.clip if animation_enabled else &""
	if act.step_index >= 0:
		person.chain_job = person.job_id
	if act.free_choice != &"":
		person.free_choice = act.free_choice


func _day_rollover() -> void:
	## A new representative day: chain progress, blocked cache, free-time choice and
	## reports reset; adults without an ambition receive one.
	var key := society.day_label
	if key == _day_key:
		return
	_day_key = key
	for person in society.persons.values():
		if not person.alive or person.departed:
			continue
		person.chain_job = &""
		person.chain_step = -1
		person.chain_blocked_step = -1
		person.chain_blocked = ""
		person.chain_clip = &""
		person.free_choice = &""
		person.activity_reason = ""
		ensure_ambition(person)


func _update_energy(sim_delta: float, season_seconds: float) -> void:
	for person in society.persons.values():
		if not person.alive or person.departed:
			continue
		match person.current_activity:
			&"SLEEPING":
				person.energy = minf(100.0, person.energy + sim_delta * BehaviourRules.ENERGY_SLEEP_RESTORE)
			&"EATING":
				person.energy = minf(100.0, person.energy + sim_delta * BehaviourRules.ENERGY_EAT_RESTORE)
			&"RESTING":
				person.energy = minf(100.0, person.energy + sim_delta * BehaviourRules.ENERGY_REST_RESTORE)
			&"WORKING", &"TRAVELLING":
				if BehaviourRules.is_work_time(season_seconds) and _is_worker(person):
					person.energy = maxf(0.0, person.energy - sim_delta * BehaviourRules.ENERGY_WORK_DRAIN)


func _accumulate_lost_time(sim_delta: float, season_seconds: float) -> void:
	## Work time lost to fighting, drill, sickness, refusal or waiting. Walking to work and
	## normal breaks happen outside the work windows and never count as lost.
	if not BehaviourRules.is_work_time(season_seconds):
		return
	for person in society.persons.values():
		if not person.alive or person.departed or not _is_worker(person):
			continue
		if person.current_activity == &"WORKING":
			continue
		person.lost_work_seconds = minf(BehaviourRules.WORK_SECONDS, person.lost_work_seconds + sim_delta)


func _is_worker(person: PersonData) -> bool:
	return person.age >= MIN_WORK_AGE and person.job_id != &"" \
		and (society.jobs.has(person.job_id) or chains.has(person.job_id))


# ------------------------------------------------------------------ evaluation

func _evaluate(person: PersonData, season_seconds: float) -> Activity:
	## Highest rule that applies wins: danger, health, player command (own order, village
	## bell), then the daily schedule and free choice inside the free block.
	if danger.has(person.id):
		var danger_act := Activity.new()
		danger_act.layer = Activity.Layer.DANGER
		danger_act.state = &"SHELTERING"
		danger_act.target = &"home"
		danger_act.reason = "Danger: %s — taking shelter at home" % str(danger[person.id])
		return danger_act
	if person.health < BehaviourRules.HEALTH_REST_THRESHOLD:
		var sick_act := Activity.new()
		sick_act.layer = Activity.Layer.HEALTH
		sick_act.state = &"SICK"
		sick_act.target = &"home"
		sick_act.reason = "Health low (%.0f): resting at home" % person.health
		return sick_act
	if not person.command.is_empty():
		return _command_activity(person)
	var bell_act := _bell_activity(person, season_seconds)
	if bell_act != null:
		return bell_act
	return _schedule_activity(person, season_seconds)


func _command_activity(person: PersonData) -> Activity:
	var act := Activity.new()
	act.layer = Activity.Layer.COMMAND
	var cmd_type := str(person.command.get("type", "move"))
	var target := str(person.command.get("target", "rally_point"))
	match cmd_type:
		"to_arms":
			# Call to arms (§5.2): stop work, fetch gear or rally at the rally point, fight;
			# adults 55+ defend only near home.
			var phase := str(person.command.get("phase", "rally"))
			var role := CombatRules.role_name(StringName(str(person.command.get("role", "militia"))))
			if bool(person.command.get("home_defence", false)):
				act.state = &"WAITING"
				act.target = &"home"
				act.reason = "To arms: defending near home"
			elif phase == "fight":
				act.state = &"FIGHTING"
				act.target = &"rally_point"
				act.reason = "Fighting: %s" % role
			elif phase == "muster":
				act.state = &"PREPARING_FOR_WORK"
				act.target = &"armoury"
				act.reason = "To arms: fetching gear from the armoury (%s)" % role
			else:
				act.state = &"PREPARING_FOR_WORK"
				act.target = &"rally_point"
				act.reason = "To arms: rallying at the rally point (%s)" % role
		"hold":
			act.state = &"WAITING"
			act.reason = "Order: holding position"
		"attack":
			act.state = &"FIGHTING"
			act.reason = "Order: attacking"
		"follow":
			act.state = &"TRAVELLING"
			act.reason = "Order: following"
		"guard":
			act.state = &"WAITING"
			act.reason = "Order: guarding %s" % target
		"retreat":
			act.state = &"TRAVELLING"
			act.target = &"home"
			act.reason = "Order: retreating home"
		_:
			act.state = &"TRAVELLING"
			act.target = StringName(target)
			act.reason = "Order: moving to %s" % target
	return act


func _bell_activity(person: PersonData, season_seconds: float) -> Activity:
	## Village bell (§7): alarm, fire or gathering — a village-wide player command.
	if not bell_active(season_seconds):
		return null
	var signal_name: StringName = bell.get("signal", &"alarm")
	var act := Activity.new()
	act.layer = Activity.Layer.COMMAND
	if signal_name == &"gathering":
		act.state = &"SOCIALIZING"
		act.target = &"village_center"
		act.reason = "Bell: %s" % str(BehaviourRules.BELL_TEXT.get(&"gathering", "gathering"))
	elif signal_name == &"fire":
		act.state = &"HOUSEHOLD_TASK"
		act.target = &"village_center"
		act.reason = "Bell: %s" % str(BehaviourRules.BELL_TEXT.get(&"fire", "fire"))
	else:
		if _can_answer_alarm(person):
			act.state = &"PREPARING_FOR_WORK"
			act.target = &"rally_point"
			act.reason = "Bell: %s" % str(BehaviourRules.BELL_TEXT.get(&"alarm", "alarm"))
		else:
			act.state = &"SHELTERING"
			act.target = &"home"
			act.reason = "Bell: alarm — staying in shelter"
	return act


func _can_answer_alarm(person: PersonData) -> bool:
	## Who can answer the call to arms (§5.1): adults 18-54 with health 40+; elders only near
	## home; children, youth, pregnant and seriously ill people never fight.
	if person.age < ADULT_AGE or person.age >= ELDER_AGE:
		return false
	if person.pregnant or person.health < FIGHT_MIN_HEALTH:
		return false
	return true


func _schedule_activity(person: PersonData, season_seconds: float) -> Activity:
	var act := Activity.new()
	act.layer = Activity.Layer.SCHEDULE
	var t := fposmod(season_seconds, DailySchedule.DAY_SECONDS)
	var phase := DailySchedule.phase_at(t)
	var phase_name := str(phase["name"])
	var child: bool = person.age < MIN_WORK_AGE
	var worker := _is_worker(person)
	match phase_name:
		"SLEEP":
			act.state = &"SLEEPING"
			act.target = &"home"
			act.reason = "Sleeping at home"
			return act
		"BREAKFAST":
			act.state = &"EATING"
			act.target = &"home"
			act.reason = "Breakfast at home"
			return act
		"MIDDAY_MEAL":
			act.state = &"EATING"
			if worker and float(person.packed_food) > 0.0:
				act.target = &"workplace"
				act.reason = "Midday meal: packed food"
			else:
				act.target = &"home"
				act.reason = "Midday meal at home"
			return act
		"HOME":
			if t - float(phase["start"]) < DailySchedule.EVENING_MEAL_SECONDS:
				act.state = &"EATING"
				act.target = &"home"
				act.reason = "Evening meal at home"
				return act
			return _free_time_activity(person, act)
		"TRAVEL", "MORNING_WORK", "AFTERNOON_WORK":
			# The 20-80 s block is travel to work plus work: the first chain step starts at 20 s
			# (fetch tool, pick tree, ...), so the 100 s chain fills both work windows.
			if child:
				act.state = &"IDLE"
				act.target = &"home"
				act.reason = "Child: playing and helping at home"
				return act
			if not worker:
				act.state = &"IDLE"
				act.target = &"home"
				act.reason = "No job assigned — waiting for work"
				return act
			return _work_activity(person, t, act)
	return act


func _free_time_activity(person: PersonData, act: Activity) -> Activity:
	## One free activity per day, chosen by score (family, friend, church, market, reading,
	## self-practice, rest; children play, study or help). Low energy rests instead.
	act.layer = Activity.Layer.FREE
	if person.energy < BehaviourRules.ENERGY_LOW:
		# Exhausted people rest instead of free activities, even if the day's choice was another.
		person.free_choice = &"rest"
	elif person.free_choice == &"":
		var household := society.household_of(person)
		var ctx := {
			"has_children": _household_has_children(household),
			"has_family": household != null and household.member_ids.size() > 1,
			"church_open": society.has_church,
			"school_open": society.has_school,
			"household_coins": society.treasury.balance("house_%d" % household.id) if household != null else 0,
		}
		var choice := BehaviourRules.choose_free_activity(person, ctx)
		person.free_choice = choice["id"]
	var result := BehaviourRules.free_activity_result(person.free_choice)
	act.state = result["state"]
	act.reason = result["reason"]
	act.free_choice = person.free_choice
	match person.free_choice:
		&"church":
			act.target = &"church"
		&"market":
			act.target = &"market"
		&"reading":
			act.target = &"school"
		&"practice":
			act.target = &"workplace"
		_:
			act.target = &"home"
	return act


func _household_has_children(household: HouseholdData) -> bool:
	if household == null:
		return false
	for member_id in household.member_ids:
		var member: PersonData = society.persons.get(member_id)
		if member != null and member.alive and member.age < ADULT_AGE:
			return true
	return false


func _work_activity(person: PersonData, t: float, act: Activity) -> Activity:
	## Walks the job chain of the current season: the step running at the elapsed work time.
	## A blocked step waits (lost time) or runs its fallback step (time still worked).
	var job_id := person.job_id
	var job_name := _job_name(job_id)
	var chain: JobChain = chains.get(job_id)
	if chain == null:
		act.state = &"WORKING"
		act.target = &"workplace"
		act.reason = "Working (%s)" % job_name
		return act
	var steps := chain.steps_for_season(society.current_season)
	if steps.is_empty():
		act.state = &"WORKING"
		act.target = &"workplace"
		act.reason = "Working (%s, no season steps)" % job_name
		return act
	var elapsed := BehaviourRules.work_elapsed(t)
	var index := steps.size() - 1
	var acc := 0.0
	for i in steps.size():
		acc += steps[i].seconds
		if elapsed < acc:
			index = i
			break
	var step: JobStep = steps[index]
	if person.chain_blocked_step != index:
		person.chain_step = index
		person.chain_blocked_step = index
		person.chain_blocked = _block_reason(person, step)
		if person.chain_blocked != "":
			_report_blocked(person, step, person.chain_blocked)
	act.step_index = index
	act.step_id = step.id
	act.blocked_reason = person.chain_blocked
	if person.chain_blocked != "":
		var fallback: JobStep = null
		if step.fallback_step != &"":
			fallback = chain.find_step(step.fallback_step)
		if step.on_blocked == &"wait" or fallback == null:
			act.state = &"WAITING"
			act.target = step.target
			act.reason = "Waiting: %s (%s)" % [person.chain_blocked, job_name]
			return act
		act.state = &"WORKING"
		act.target = fallback.target
		act.clip = fallback.clip
		act.step_id = fallback.id
		act.reason = "Working: %s (%s) — %s" % [_step_text(fallback), job_name, person.chain_blocked]
		return act
	act.state = &"WORKING"
	act.target = step.target
	act.clip = step.clip
	act.reason = "Working: %s (%s)" % [_step_text(step), job_name]
	return act


func _step_text(step: JobStep) -> String:
	return step.description if step.description != "" else str(step.id)


func _block_reason(person: PersonData, step: JobStep) -> String:
	## "" when the step can run; otherwise the player-readable reason it is blocked.
	var item := step.needs_item
	if item == &"":
		return ""
	var household := society.household_of(person)
	if String(item).begins_with("tool_"):
		if society.has_usable_tool(person, item):
			return ""
		return "missing tool: %s" % _item_name(item)
	match item:
		&"seed":
			if household == null or float(household.stock.get("food", 0.0)) < SEED_FOOD_MIN:
				return "no seed"
			return ""
		&"materials":
			if household == null or float(household.stock.get("wood", 0.0)) < BUILDER_WOOD_MIN:
				return "missing materials: wood"
			return ""
		&"storage":
			if household == null:
				return "no store"
			if float(household.stock.get("food", 0.0)) >= society.food_storage_capacity(household) - 0.0001:
				return "storage full"
			return ""
	return ""


func _report_blocked(person: PersonData, step: JobStep, block: String) -> void:
	var report := {
		"season": society.day_label,
		"person_id": person.id,
		"person": person.name,
		"job_id": String(person.job_id),
		"step": String(step.id),
		"reason": block,
		"message": "%s is blocked at %s (%s): %s" % [person.name, _step_text(step), _job_name(person.job_id), block],
	}
	reports.append(report)
	while reports.size() > MAX_REPORTS:
		reports.remove_at(0)
	activity_reported.emit(report)


func _job_name(job_id: StringName) -> String:
	var job: JobDefinition = society.jobs.get(job_id)
	if job != null:
		return job.display_name
	return str(job_id).capitalize()


func _item_name(item_id: StringName) -> String:
	var def: ItemDefinition = society.item_definitions.get(item_id)
	if def != null:
		return def.display_name
	return str(item_id)


# ------------------------------------------------------------------ control modes

func set_mode(person_id: int, mode: StringName) -> bool:
	## Sets one person's control mode. COMMAND remembers the previous mode for Stand down.
	var person: PersonData = society.persons.get(person_id)
	if person == null or not person.alive or person.departed:
		return false
	if not BehaviourRules.MODES.has(mode):
		return false
	if mode == BehaviourRules.MODE_COMMAND:
		if person.mode != BehaviourRules.MODE_COMMAND:
			person.previous_mode = person.mode
		person.mode = BehaviourRules.MODE_COMMAND
	else:
		person.mode = mode
		if mode == BehaviourRules.MODE_FREE and person.age >= ADULT_AGE:
			choose_free_job(person)
	return true


func set_mode_for_group(person_ids: Array, mode: StringName) -> int:
	var changed := 0
	for person_id in person_ids:
		if set_mode(int(person_id), mode):
			changed += 1
	return changed


func set_mode_for_job(job_id: StringName, mode: StringName) -> int:
	var changed := 0
	for person in society.persons.values():
		if person.alive and not person.departed and person.job_id == job_id:
			if set_mode(person.id, mode):
				changed += 1
	return changed


func set_mode_for_all(mode: StringName) -> int:
	var changed := 0
	for person in society.persons.values():
		if person.alive and not person.departed:
			if set_mode(person.id, mode):
				changed += 1
	return changed


func issue_command(person_id: int, command: Dictionary) -> bool:
	## Player order (move, hold, attack, follow, guard, retreat). Empty = stand down.
	if command.is_empty():
		return stand_down(person_id)
	if not set_mode(person_id, BehaviourRules.MODE_COMMAND):
		return false
	var person: PersonData = society.persons.get(person_id)
	person.command = command.duplicate(true)
	return true


func stand_down(person_id: int) -> bool:
	## Ends COMMAND: the order is cleared and the previous mode returns.
	var person: PersonData = society.persons.get(person_id)
	if person == null or not person.alive or person.departed:
		return false
	person.command = {}
	if person.mode == BehaviourRules.MODE_COMMAND:
		person.mode = person.previous_mode if person.previous_mode != &"" else BehaviourRules.MODE_ASSIGNED
	return true


func set_danger(person_id: int, reason: String) -> void:
	danger[person_id] = reason


func clear_danger(person_id: int) -> void:
	danger.erase(person_id)


# ------------------------------------------------------------------ village bell

func ring_bell(signal_name: StringName, season_seconds: float) -> bool:
	## Village bell (§7): alarm, fire or gathering. An alarm forces an immediate decision.
	if not BehaviourRules.BELL_SIGNALS.has(signal_name):
		return false
	bell = {"signal": signal_name, "started": season_seconds, "duration": BehaviourRules.BELL_DURATION}
	society.record_chronicle(-1, "bell", str(BehaviourRules.BELL_CHRONICLE.get(signal_name, "The village bell rang.")))
	decide_all(season_seconds)
	return true


func clear_bell() -> void:
	bell = {}


func bell_active(season_seconds: float) -> bool:
	if bell.is_empty():
		return false
	var elapsed := season_seconds - float(bell.get("started", -1.0))
	return elapsed >= 0.0 and elapsed < float(bell.get("duration", BehaviourRules.BELL_DURATION))


func _expire_bell(season_seconds: float) -> void:
	if not bell.is_empty() and not bell_active(season_seconds):
		bell = {}


# ------------------------------------------------------------------ work share

func work_share(person) -> float:
	## Output multiplier from the work time lost this representative day (1.0 = nothing lost).
	var data: PersonData = null
	if person is int:
		data = society.persons.get(person)
	elif person is PersonData:
		data = person
	if data == null:
		return 1.0
	return BehaviourRules.work_share(float(data.lost_work_seconds))


# ------------------------------------------------------------------ season hooks

func on_season_ended(season_name: String, summary: Dictionary) -> void:
	## Season-end behaviour settlement: spirit drifts toward household satisfaction, adults
	## without an ambition receive one, fulfilled ambitions are granted, FREE-mode people
	## pick their job for next season, and per-day state resets for the new representative day.
	if society == null:
		return
	for person in society.persons.values():
		if not person.alive or person.departed:
			continue
		var household := society.household_of(person)
		if household != null:
			person.spirit = clampf(move_toward(person.spirit, household.satisfaction,
				BehaviourRules.SPIRIT_DRIFT), 0.0, 100.0)
		ensure_ambition(person)
		if _ambition_met(person):
			_grant_ambition(person, summary)
		if person.mode == BehaviourRules.MODE_FREE and person.age >= ADULT_AGE:
			choose_free_job(person)
	for person in society.persons.values():
		person.lost_work_seconds = 0.0
		person.chain_job = &""
		person.chain_step = -1
		person.chain_blocked_step = -1
		person.chain_blocked = ""
		person.chain_clip = &""
		person.free_choice = &""
	reports.clear()


func choose_free_job(person: PersonData) -> Dictionary:
	## FREE mode: once per season the person scores every production job and changes only if
	## the new score is at least 0.15 higher and the workplace has a free place (§2.1).
	var result := BehaviourRules.best_free_job(society, person)
	if bool(result["change"]):
		var new_job: StringName = result["job_id"]
		if society.assign_job(person.id, new_job):
			society.record_chronicle(person.id, "job_choice",
				"%s chose to work as %s" % [person.name, _job_name(new_job)])
	return result


# ------------------------------------------------------------------ ambitions and names

func ensure_ambition(person: PersonData) -> void:
	## Every adult has one wish: own a house, master a craft, send a child to school (§7).
	if person.ambition != &"" or person.age < ADULT_AGE:
		return
	var roll := rng.randf()
	if roll < 0.40:
		person.ambition = BehaviourRules.AMBITION_MASTER_CRAFT
		person.ambition_job = _best_craft_job(person)
	elif roll < 0.75:
		person.ambition = BehaviourRules.AMBITION_OWN_HOUSE
	else:
		person.ambition = BehaviourRules.AMBITION_SEND_CHILD_SCHOOL


func _best_craft_job(person: PersonData) -> StringName:
	var best: StringName = &"farmer"
	var best_score := -1.0
	for job_id in CRAFT_JOB_ORDER:
		var job: JobDefinition = society.jobs.get(job_id)
		if job == null:
			continue
		var score := SocietyRules.aptitude(person, job)
		if score > best_score:
			best_score = score
			best = job_id
	return best


func _ambition_met(person: PersonData) -> bool:
	if person.ambition == &"" or person.ambition_done or person.age < ADULT_AGE:
		return false
	match person.ambition:
		BehaviourRules.AMBITION_OWN_HOUSE:
			return _owns_house(person)
		BehaviourRules.AMBITION_MASTER_CRAFT:
			return float(person.skills.get(person.ambition_job, 0.0)) >= BehaviourRules.MASTER_CRAFT_SKILL
		BehaviourRules.AMBITION_SEND_CHILD_SCHOOL:
			if not society.has_school:
				return false
			for child in society.children_of(person.id):
				if child.alive and not child.departed and child.age >= 6 and child.age < ADULT_AGE:
					return true
			return false
	return false


func _owns_house(person: PersonData) -> bool:
	## The person is the lowest-id living adult of a household they formed, without parents.
	var household := society.household_of(person)
	if household == null or household.orphaned:
		return false
	for member_id in household.member_ids:
		if member_id == person.father_id or member_id == person.mother_id:
			return false
	var lowest := -1
	for member_id in household.member_ids:
		var member: PersonData = society.persons.get(member_id)
		if member != null and member.alive and not member.departed and member.is_adult():
			if lowest < 0 or member.id < lowest:
				lowest = member.id
	return lowest == person.id


func _grant_ambition(person: PersonData, summary: Dictionary) -> void:
	person.ambition_done = true
	person.spirit = minf(100.0, person.spirit + BehaviourRules.AMBITION_SPIRIT_BONUS)
	summary["ambitions_granted"] = int(summary.get("ambitions_granted", 0)) + 1
	society.record_chronicle(person.id, "ambition", "%s fulfilled an ambition: %s" % [person.name, _ambition_text(person)])
	if person.ambition == BehaviourRules.AMBITION_MASTER_CRAFT:
		society.award_title(person.id, "the %s" % _job_name(person.ambition_job))


func _ambition_text(person: PersonData) -> String:
	match person.ambition:
		BehaviourRules.AMBITION_OWN_HOUSE:
			return "owns a house"
		BehaviourRules.AMBITION_MASTER_CRAFT:
			return "mastered the craft of %s" % _job_name(person.ambition_job)
		BehaviourRules.AMBITION_SEND_CHILD_SCHOOL:
			return "sent a child to school"
	return "ambition fulfilled"


# ------------------------------------------------------------------ save / load

func to_dict() -> Dictionary:
	var danger_map: Dictionary = {}
	for person_id in danger:
		danger_map[person_id] = danger[person_id]
	var report_list: Array = []
	for report in reports:
		report_list.append(report.duplicate(true))
	return {
		"rng_state": str(rng.state),
		"animation_enabled": animation_enabled,
		"bell": bell.duplicate(),
		"danger": danger_map,
		"reports": report_list,
		"decision_accum": _accum,
		"day_key": _day_key,
		"schedule_key": _schedule_key,
		"phase_name": _phase_name,
	}


func from_dict(data: Dictionary) -> void:
	rng.state = int(str(data.get("rng_state", str(rng.state))))
	animation_enabled = bool(data.get("animation_enabled", true))
	bell = {}
	var raw_bell: Dictionary = data.get("bell", {})
	if not raw_bell.is_empty():
		bell = {
			"signal": StringName(str(raw_bell.get("signal", "alarm"))),
			"started": float(raw_bell.get("started", 0.0)),
			"duration": float(raw_bell.get("duration", BehaviourRules.BELL_DURATION)),
		}
	danger.clear()
	for person_id in data.get("danger", {}):
		danger[int(person_id)] = str(data["danger"][person_id])
	reports.clear()
	for report in data.get("reports", []):
		reports.append(report.duplicate(true))
	_accum = float(data.get("decision_accum", 0.0))
	_day_key = str(data.get("day_key", ""))
	_schedule_key = str(data.get("schedule_key", ""))
	_phase_name = str(data.get("phase_name", ""))
