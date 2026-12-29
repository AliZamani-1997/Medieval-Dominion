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


func attr(key: String) -> float:
	return float(attributes.get(key, 0.0))


func is_adult() -> bool:
	return age >= 18
