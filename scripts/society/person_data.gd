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


func attr(key: String) -> float:
	return float(attributes.get(key, 0.0))


func is_adult() -> bool:
	return age >= 18
