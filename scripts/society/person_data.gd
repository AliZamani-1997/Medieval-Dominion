class_name PersonData
extends RefCounted
## Runtime state of one person (Society System §10). Plain data, saved as dictionaries.

enum Sex { MALE, FEMALE }

var id: int = 0
var name: String = ""
var sex: Sex = Sex.MALE
var age: int = 18
## strength, speed, technical, intellect, resilience, literacy, knowledge, religiousness (0..100)
var attributes: Dictionary = {}
## job id -> 0..100
var skills: Dictionary = {}
var job_id: StringName = &""
## Jobs held before the current one (family trade, free job choice).
var former_jobs: Array[StringName] = []
var pregnant: bool = false
var household_id: int = -1
var family_id: int = -1
var father_id: int = -1
var mother_id: int = -1
var partner_id: int = -1
var alive: bool = true
## True when the person left the village (household departure), not a death.
var departed: bool = false
## Visual daily activity state (Closed Living Economy §5.2).
var current_activity: StringName = &"IDLE"
## Player-readable reason for the current activity (Character Behaviour System §1.4).
var activity_reason: String = ""
## Priority layer that chose the current activity: DANGER, HEALTH, COMMAND, SCHEDULE, FREE.
var activity_layer: StringName = &"SCHEDULE"
## Worn clothing: slot name (BODY_CLOTHING, ...) -> item instance id.
var clothing_slots: Dictionary = {}
## Tool instance carried for work (-1 = none).
var tool_instance_id: int = -1
## Food carried for the day (part of daily_ration, packed for workers who eat midday away).
var packed_food: float = 0.0
## Representative-day food: ration allocated for today's meals and how much is eaten so far.
var daily_ration: float = 0.0
var meals_eaten: float = 0.0
## Personal needs and condition values (Closed Living Economy §5.3-5.4, S8).
## hunger 0 fed .. 100 starving; fatigue 0 rested .. 100 exhausted;
## warmth 0 freezing .. 100 warm; health 0 .. 100; social_need 0 isolated .. 100 fulfilled.
var hunger: float = 0.0
var fatigue: float = 0.0
var warmth: float = 100.0
var health: float = 100.0
var social_need: float = 70.0
## Personal satisfaction 0..100 derived from the needs (Closed Living Economy §13.1).
var personal_satisfaction: float = 70.0

# ---- Character Behaviour System (§2-§4, §7, §9) ----

## Control mode: ASSIGNED (default), FREE or COMMAND (Character Behaviour System §2).
var mode: StringName = &"ASSIGNED"
## Mode restored when a COMMAND ends with Stand down.
var previous_mode: StringName = &"ASSIGNED"
## Player order while in COMMAND mode ({} = none): {"type": "move", "target": "..."}.
var command: Dictionary = {}
## Animation clip of the current job chain step (visual only).
var chain_clip: StringName = &""
## Job whose chain is being worked and the current step index (-1 = none).
var chain_job: StringName = &""
var chain_step: int = -1
var chain_blocked_step: int = -1
var chain_blocked: String = ""
## Energy 0 exhausted .. 100 rested; spirit 0..100 (household satisfaction plus memories).
var energy: float = 100.0
var spirit: float = 70.0
## Work seconds lost this representative day (fighting, drill, sickness, refusal, waiting).
var lost_work_seconds: float = 0.0
## Free-time choice of the day (family, friend, church, market, reading, practice, rest, play...).
var free_choice: StringName = &""
## Personal ambition, the job it wants to master, and whether it has been granted (§7).
var ambition: StringName = &""
var ambition_job: StringName = &""
var ambition_done: bool = false
## Earned names ("the Builder", "Wolfslayer").
var titles: Array[String] = []
## Life chronicle: latest entries for this person; older entries are counted (§7, §9).
var chronicle: Array[Dictionary] = []
var chronicle_older: int = 0

# ---- Character Behaviour System §5-§6 (S11) ----

## Combat skills 0..100 (melee, archery, defence, conditioning, discipline, leadership, field_care).
var combat_skills: Dictionary = {}
## Idle seasons per combat skill (after 4 idle seasons an unused skill fades by 2 per season).
var combat_skill_idle: Dictionary = {}
## Peak value per combat skill (unused skills never fade below half their peak).
var combat_skill_peaks: Dictionary = {}
## Recovering from battle wounds: health returns over 1-2 seasons; wounded people do not fight.
var wounded: bool = false
## Number of battle scars kept (each: -5 one physical attribute, +5 discipline).
var scars: int = 0


func attr(key: String) -> float:
	return float(attributes.get(key, 0.0))


func combat_skill(skill_id: StringName) -> float:
	return float(combat_skills.get(skill_id, 0.0))


func is_adult() -> bool:
	return age >= 18
