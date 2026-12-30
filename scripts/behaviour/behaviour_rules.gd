class_name BehaviourRules
extends RefCounted
## Character Behaviour System formulas (docs/rules/Medieval_Dominion_Character_Behaviour_System.md).
## Pure static functions: work share, free job scoring, free-time scoring. No state.

const MODE_ASSIGNED: StringName = &"ASSIGNED"
const MODE_FREE: StringName = &"FREE"
const MODE_COMMAND: StringName = &"COMMAND"
const MODES: Array[StringName] = [&"ASSIGNED", &"FREE", &"COMMAND"]

## One decision every 0.5 s of simulation time (§4.2).
const DECISION_INTERVAL := 0.5
## Scheduled work per representative day and its two windows (day seconds).
const WORK_SECONDS := 100.0
const WORK_START := 20.0
const WORK_END_MORNING := 80.0
const WORK_START_AFTERNOON := 100.0
const WORK_END := 140.0
## Work windows of the 100 s work day: 20-80 (travel to work + work) and 100-140. Travel to
## work is part of the work block and never counts as lost, but a blocked or interrupted worker
## loses time from the start of the block.
const WORK_TIME_WINDOWS: Array[Vector2] = [Vector2(20.0, 80.0), Vector2(100.0, 140.0)]
const FREE_START := 140.0
const FREE_END := 160.0
## Health below this: the person rests at home instead of working or socialising (§3).
const HEALTH_REST_THRESHOLD := 25.0

# Free job choice (§2.1).
const FREE_JOB_CHANGE_MARGIN := 0.15
const SCORE_APTITUDE := 0.40
const SCORE_NEED := 0.30
const SCORE_FAMILY := 0.15
const SCORE_AMBITION := 0.15
## Target stock per household for goods that are not consumed (stone is sold, not eaten).
const STONE_STOCK_TARGET_PER_HOUSEHOLD := 5.0

# Personal states (§3.2).
const ENERGY_LOW := 20.0
const ENERGY_WORK_DRAIN := 0.4       # per second of work: 40 over the 100 s work day
const ENERGY_SLEEP_RESTORE := 2.25   # per second of sleep: 45 over the 20 s sleep block
const ENERGY_EAT_RESTORE := 0.15
const ENERGY_REST_RESTORE := 0.25
const SPIRIT_DRIFT := 5.0
const AMBITION_SPIRIT_BONUS := 15.0

# Village bell (§7): one button, three signals, readable for a short window.
const BELL_DURATION := 30.0
const BELL_SIGNALS: Array[StringName] = [&"alarm", &"fire", &"gathering"]
const BELL_TEXT: Dictionary = {
	&"alarm": "alarm — taking up arms at the rally point",
	&"fire": "fire — joining the bucket line",
	&"gathering": "gathering — coming to the square",
}
const BELL_CHRONICLE: Dictionary = {
	&"alarm": "The village bell rang the alarm.",
	&"fire": "The village bell rang the fire alarm.",
	&"gathering": "The village bell called a gathering.",
}

# Personal ambitions (§7).
const AMBITION_OWN_HOUSE: StringName = &"own_house"
const AMBITION_MASTER_CRAFT: StringName = &"master_craft"
const AMBITION_SEND_CHILD_SCHOOL: StringName = &"send_child_school"
const AMBITIONS: Array[StringName] = [&"own_house", &"master_craft", &"send_child_school"]
const MASTER_CRAFT_SKILL := 80.0
const EARNED_NAME_SKILL := 90.0

# Chronicle limits (§9).
const MAX_CHRONICLE_PERSON := 40
const MAX_CHRONICLE_VILLAGE := 200

# Free-time activity results: choice id -> activity state and readable reason (§3.3).
const FREE_ACTIVITY_STATES: Dictionary = {
	&"family": &"SOCIALIZING",
	&"friend": &"SOCIALIZING",
	&"church": &"WORSHIP",
	&"market": &"SHOPPING",
	&"reading": &"STUDYING",
	&"practice": &"WORKING",
	&"rest": &"RESTING",
	&"play": &"SOCIALIZING",
	&"study": &"STUDYING",
	&"help": &"HOUSEHOLD_TASK",
}
const FREE_ACTIVITY_REASONS: Dictionary = {
	&"family": "Free time: with family at home",
	&"friend": "Free time: visiting a friend",
	&"church": "Free time: evening prayer at church",
	&"market": "Free time: browsing the market",
	&"reading": "Free time: reading at school",
	&"practice": "Free time: practising the craft",
	&"rest": "Free time: resting at home",
	&"play": "Child: playing with friends",
	&"study": "Child: studying at home",
	&"help": "Child: helping at home",
}
const ADULT_FREE_ORDER: Array[StringName] = [
	&"family", &"friend", &"church", &"market", &"reading", &"practice", &"rest",
]
const CHILD_FREE_ORDER: Array[StringName] = [&"play", &"study", &"help"]


static func work_share(lost_seconds: float) -> float:
	## Output multiplier: 1.0 with nothing lost, 0.0 when the whole 100 s day was lost.
	return clampf(1.0 - maxf(lost_seconds, 0.0) / WORK_SECONDS, 0.0, 1.0)


static func work_elapsed(season_seconds: float) -> float:
	## Seconds of the 100 s chain clock elapsed so far (20-80 s and 100-140 s windows).
	var t := fposmod(season_seconds, DailySchedule.DAY_SECONDS)
	var elapsed := clampf(t - WORK_START, 0.0, WORK_END_MORNING - WORK_START)
	elapsed += clampf(t - WORK_START_AFTERNOON, 0.0, WORK_END - WORK_START_AFTERNOON)
	return elapsed


static func is_work_time(season_seconds: float) -> bool:
	## True only while the person is expected to be working (travel and breaks are excluded).
	var t := fposmod(season_seconds, DailySchedule.DAY_SECONDS)
	for window in WORK_TIME_WINDOWS:
		if t >= window.x and t < window.y:
			return true
	return false


static func is_free_time(season_seconds: float) -> bool:
	## Home and free time block after the evening meal (140-160 s).
	var t := fposmod(season_seconds, DailySchedule.DAY_SECONDS)
	return t >= FREE_START and t < FREE_END


static func aptitude_fit(person: PersonData, job: JobDefinition) -> float:
	## Job aptitude (0.5..1.5) mapped to 0..1 for the free job score.
	if job == null:
		return 0.0
	return clampf((SocietyRules.aptitude(person, job) - 0.5) / 1.0, 0.0, 1.0)


static func family_trade(society: PopulationManager, person: PersonData, job_id: StringName) -> float:
	## 1 if a parent holds or held this job (§2.1).
	for parent_id in [person.father_id, person.mother_id]:
		var parent: PersonData = society.persons.get(parent_id)
		if parent == null:
			continue
		if parent.job_id == job_id or parent.former_jobs.has(job_id):
			return 1.0
	return 0.0


static func ambition_match(person: PersonData, job_id: StringName) -> float:
	## 1 if the job serves the personal ambition (master a craft).
	if person.ambition == AMBITION_MASTER_CRAFT and person.ambition_job == job_id:
		return 1.0
	return 0.0


static func village_need(society: PopulationManager, job: JobDefinition) -> float:
	## 0..1: how far the village stock is below the reserve for the job's product.
	if job == null or job.product == &"":
		return 0.0
	var good := String(job.product)
	var total := 0.0
	var target := 0.0
	for household in society.households.values():
		total += float(household.stock.get(good, 0.0))
		match good:
			"food":
				target += society.reserve_food(household)
			"wood":
				target += society.reserve_wood()
			_:
				target += STONE_STOCK_TARGET_PER_HOUSEHOLD
	if target <= 0.0001:
		return 1.0
	return clampf(1.0 - total / target, 0.0, 1.0)


static func has_free_place(society: PopulationManager, job: JobDefinition) -> bool:
	## Workplace places from the JobDefinition; 0 means unlimited.
	if job == null or job.workplace_places <= 0:
		return true
	var count := 0
	for person in society.persons.values():
		if person.alive and not person.departed and person.job_id == job.id:
			count += 1
	return count < job.workplace_places


static func job_score(society: PopulationManager, person: PersonData, job: JobDefinition) -> float:
	## score = 0.40 aptitude_fit + 0.30 village_need + 0.15 family_trade + 0.15 ambition_match.
	return SCORE_APTITUDE * aptitude_fit(person, job) \
		+ SCORE_NEED * village_need(society, job) \
		+ SCORE_FAMILY * family_trade(society, person, job.id) \
		+ SCORE_AMBITION * ambition_match(person, job.id)


static func best_free_job(society: PopulationManager, person: PersonData) -> Dictionary:
	## Free mode choice (§2.1): the person's best-scoring job, changed only when it beats the
	## current one by at least 0.15 and the workplace has a free place. Wage jobs are never
	## self-selected because they cost the village a wage.
	var current_job: JobDefinition = society.jobs.get(person.job_id)
	var current_score := 0.0
	if current_job != null:
		current_score = job_score(society, person, current_job)
	var best_job: JobDefinition = null
	var best_score := -1.0
	var ids: Array = society.jobs.keys()
	ids.sort()
	for job_id in ids:
		var job: JobDefinition = society.jobs[job_id]
		if job.wage > 0:
			continue
		if job.id != person.job_id and not has_free_place(society, job):
			continue
		var score := job_score(society, person, job)
		if score > best_score:
			best_score = score
			best_job = job
	var change := false
	if best_job != null and best_job.id != person.job_id:
		# A wage job given by the player is kept; only production jobs compete.
		if current_job != null and current_job.wage > 0:
			change = false
		elif best_score - current_score >= FREE_JOB_CHANGE_MARGIN:
			change = true
	return {
		"job_id": best_job.id if best_job != null else person.job_id,
		"score": best_score,
		"current_job_id": person.job_id,
		"current_score": current_score,
		"change": change,
	}


static func choose_free_activity(person: PersonData, ctx: Dictionary) -> Dictionary:
	## One free-time activity per day, chosen by score (§3.3). Low energy forces rest.
	## Children play, study or help at home.
	var scores: Dictionary = {}
	if person.age < 18:
		scores[&"play"] = 0.5 + person.attr("speed") / 200.0
		scores[&"study"] = (0.5 + person.attr("intellect") / 200.0) if bool(ctx.get("school_open", false)) else -1.0
		scores[&"help"] = 0.4
		return _pick(&"play", scores, CHILD_FREE_ORDER)
	if person.energy < ENERGY_LOW:
		return _pick(&"rest", {&"rest": 1.0}, ADULT_FREE_ORDER)
	scores[&"rest"] = 1.2 * (100.0 - person.energy) / 100.0
	scores[&"family"] = 0.6 + (0.2 if bool(ctx.get("has_children", false)) else 0.0) \
		+ (0.1 if bool(ctx.get("has_family", false)) else 0.0)
	scores[&"friend"] = 0.5
	scores[&"church"] = person.attr("religiousness") / 100.0 if bool(ctx.get("church_open", false)) else -1.0
	scores[&"market"] = 0.4 if int(ctx.get("household_coins", 0)) >= 2000 else -1.0
	scores[&"reading"] = person.attr("intellect") / 100.0 if bool(ctx.get("school_open", false)) else -1.0
	scores[&"practice"] = 0.6 * float(person.skills.get(person.job_id, 0.0)) / 100.0 if person.job_id != &"" else -1.0
	return _pick(&"family", scores, ADULT_FREE_ORDER)


static func _pick(default_choice: StringName, scores: Dictionary, order: Array[StringName]) -> Dictionary:
	var best: StringName = default_choice
	var best_score := -2.0
	for choice in order:
		var score := float(scores.get(choice, -1.0))
		if score > best_score:
			best_score = score
			best = choice
	return free_activity_result(best)


static func free_activity_result(choice: StringName) -> Dictionary:
	return {
		"id": choice,
		"state": FREE_ACTIVITY_STATES.get(choice, &"RESTING") as StringName,
		"reason": str(FREE_ACTIVITY_REASONS.get(choice, "Free time")),
	}
