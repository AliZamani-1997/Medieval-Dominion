class_name DailySchedule
extends RefCounted
## Visual daily routine inside a 180 s season (Design Decisions §1, Closed Living Economy §17):
## breakfast 20 s, travel + morning work 60 s, meal 20 s, work 40 s, home 20 s, sleep 20 s.
## Activities are visual; the meal phases (BREAKFAST, MIDDAY_MEAL, HOME) eat the ration that
## begin_season() allocated, so the season's food is consumed exactly once.

const DAY_SECONDS := 180.0

const PHASES: Array[Dictionary] = [
	{"name": "BREAKFAST", "start": 0.0, "end": 20.0, "activity": &"EATING"},
	{"name": "TRAVEL", "start": 20.0, "end": 30.0, "activity": &"TRAVELLING"},
	{"name": "MORNING_WORK", "start": 30.0, "end": 80.0, "activity": &"WORKING"},
	{"name": "MIDDAY_MEAL", "start": 80.0, "end": 100.0, "activity": &"EATING"},
	{"name": "AFTERNOON_WORK", "start": 100.0, "end": 140.0, "activity": &"WORKING"},
	{"name": "HOME", "start": 140.0, "end": 160.0, "activity": &"RESTING"},
	{"name": "SLEEP", "start": 160.0, "end": 180.0, "activity": &"SLEEPING"},
]

## Closed Living Economy §5.2 activity states.
const ACTIVITIES: Array[StringName] = [
	&"SLEEPING", &"WAKING", &"EATING", &"PREPARING_FOR_WORK", &"TRAVELLING", &"WORKING",
	&"RESTING", &"SOCIALIZING", &"HOUSEHOLD_TASK", &"SHOPPING", &"WORSHIP", &"SICK",
	&"UNEMPLOYED", &"IDLE",
]


static func phase_at(season_seconds: float) -> Dictionary:
	var t := fmod(season_seconds, DAY_SECONDS)
	if t < 0.0:
		t += DAY_SECONDS
	for phase in PHASES:
		if t >= float(phase["start"]) and t < float(phase["end"]):
			return phase
	return PHASES[PHASES.size() - 1]


static func activity_for(person: PersonData, season_seconds: float) -> StringName:
	## One activity per person at any time: work, sleep and travel never overlap.
	var phase := phase_at(season_seconds)
	var phase_name := str(phase["name"])
	if phase_name == "SLEEP":
		return &"SLEEPING"
	if phase_name == "BREAKFAST" or phase_name == "MIDDAY_MEAL":
		return &"EATING"
	if person.age < 14:
		return &"IDLE"
	if person.job_id == &"":
		return &"IDLE"
	return phase["activity"] as StringName
