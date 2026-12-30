class_name DailySchedule
extends RefCounted
## Visual daily routine inside a 180 s season (Design Decisions §1, Closed Living Economy §5, §17):
## breakfast 20 s, travel + morning work 60 s, midday meal 20 s, afternoon work 40 s,
## home evening 20 s (evening meal 6 s, chores / shopping / worship / social / rest 14 s), sleep 20 s.
## Activities are visual; the meal phases (BREAKFAST, MIDDAY_MEAL, HOME) eat the ration that
## begin_season() allocated, so the season's food is consumed exactly once. Needs are settled
## once per season, so a running day and an off-screen day stay equivalent.

const DAY_SECONDS := 180.0

## Evening meal share of the HOME phase (seconds from the phase start).
const EVENING_MEAL_SECONDS := 6.0
## Chores / worship / shopping switch to socialising at this offset inside the HOME phase.
const EVENING_SOCIAL_OFFSET := 13.0
const WORSHIP_MIN_RELIGIOUSNESS := 70.0

const PHASES: Array[Dictionary] = [
	{"name": "BREAKFAST", "start": 0.0, "end": 20.0, "activity": &"EATING"},
	{"name": "TRAVEL", "start": 20.0, "end": 30.0, "activity": &"TRAVELLING"},
	{"name": "MORNING_WORK", "start": 30.0, "end": 80.0, "activity": &"WORKING"},
	{"name": "MIDDAY_MEAL", "start": 80.0, "end": 100.0, "activity": &"EATING"},
	{"name": "AFTERNOON_WORK", "start": 100.0, "end": 140.0, "activity": &"WORKING"},
	{"name": "HOME", "start": 140.0, "end": 160.0, "activity": &"RESTING"},
	{"name": "SLEEP", "start": 160.0, "end": 180.0, "activity": &"SLEEPING"},
]

## Closed Living Economy §5.2 activity states plus the Character Behaviour System states
## (STUDYING for free-time reading, WAITING for a blocked chain step, SHELTERING for danger
## or a bell alarm, FIGHTING for a player attack order).
const ACTIVITIES: Array[StringName] = [
	&"SLEEPING", &"WAKING", &"EATING", &"PREPARING_FOR_WORK", &"TRAVELLING", &"WORKING",
	&"RESTING", &"SOCIALIZING", &"HOUSEHOLD_TASK", &"SHOPPING", &"WORSHIP", &"SICK",
	&"UNEMPLOYED", &"IDLE", &"STUDYING", &"WAITING", &"SHELTERING", &"FIGHTING",
]


static func phase_at(season_seconds: float) -> Dictionary:
	var t := fmod(season_seconds, DAY_SECONDS)
	if t < 0.0:
		t += DAY_SECONDS
	for phase in PHASES:
		if t >= float(phase["start"]) and t < float(phase["end"]):
			return phase
	return PHASES[PHASES.size() - 1]


static func activity_key(season_seconds: float) -> String:
	## Finer than the phase name: distinguishes the HOME sub-slices (evening meal, chores,
	## socialising) so a moving clock refreshes activities inside the same phase.
	var phase := phase_at(season_seconds)
	var phase_name := str(phase["name"])
	if phase_name != "HOME":
		return phase_name
	var t := fmod(season_seconds, DAY_SECONDS)
	if t < 0.0:
		t += DAY_SECONDS
	var since_home := t - float(phase["start"])
	if since_home < EVENING_MEAL_SECONDS:
		return "HOME:MEAL"
	if since_home < EVENING_SOCIAL_OFFSET:
		return "HOME:CHORES"
	return "HOME:SOCIAL"


static func activity_for(person: PersonData, season_seconds: float,
		shopper: bool = false, church_open: bool = false) -> StringName:
	## One activity per person at any time: work, sleep and travel never overlap.
	## `shopper` marks the household member who visits the market in the evening;
	## `church_open` lets devout non-workers attend worship instead of evening chores.
	var phase := phase_at(season_seconds)
	var phase_name := str(phase["name"])
	if phase_name == "SLEEP":
		return &"SLEEPING"
	if phase_name == "BREAKFAST" or phase_name == "MIDDAY_MEAL":
		return &"EATING"
	var t := fmod(season_seconds, DAY_SECONDS)
	if t < 0.0:
		t += DAY_SECONDS
	var worker: bool = person.age >= 14 and person.job_id != &""
	if phase_name == "HOME":
		# Evening meal at home for everyone, then rest or household/social/religious activity.
		var since_home := t - float(phase["start"])
		if since_home < EVENING_MEAL_SECONDS:
			return &"EATING"
		if worker:
			return &"RESTING"
		if shopper:
			return &"SHOPPING"
		if church_open and person.attr("religiousness") >= WORSHIP_MIN_RELIGIOUSNESS:
			return &"WORSHIP"
		if since_home < EVENING_SOCIAL_OFFSET:
			return &"HOUSEHOLD_TASK"
		return &"SOCIALIZING"
	if person.age < 14:
		return &"IDLE"
	if person.job_id == &"":
		return &"IDLE"
	return phase["activity"] as StringName
