class_name DifficultyProfile
extends Resource
## Difficulty parameters independent from failure configuration (Challenge System §10).
## Every parameter defaults to 1.0 (normal); values stay in data and can be tuned freely.

@export var profile_id: StringName = &"normal"
@export var environmental_pressure: float = 1.0
@export var resource_availability: float = 1.0
@export var economic_pressure: float = 1.0
@export var population_needs: float = 1.0
@export var animal_ecology: float = 1.0
@export var political_pressure: float = 1.0
@export var military_pressure: float = 1.0
@export var random_event_frequency: float = 1.0
@export var challenge_escalation: float = 1.0
@export var recovery_rate: float = 1.0


func to_dict() -> Dictionary:
	return {
		"profile_id": String(profile_id),
		"environmental_pressure": environmental_pressure,
		"resource_availability": resource_availability,
		"economic_pressure": economic_pressure,
		"population_needs": population_needs,
		"animal_ecology": animal_ecology,
		"political_pressure": political_pressure,
		"military_pressure": military_pressure,
		"random_event_frequency": random_event_frequency,
		"challenge_escalation": challenge_escalation,
		"recovery_rate": recovery_rate,
	}


func apply_dict(data: Dictionary) -> void:
	profile_id = StringName(str(data.get("profile_id", "normal")))
	environmental_pressure = float(data.get("environmental_pressure", 1.0))
	resource_availability = float(data.get("resource_availability", 1.0))
	economic_pressure = float(data.get("economic_pressure", 1.0))
	population_needs = float(data.get("population_needs", 1.0))
	animal_ecology = float(data.get("animal_ecology", 1.0))
	political_pressure = float(data.get("political_pressure", 1.0))
	military_pressure = float(data.get("military_pressure", 1.0))
	random_event_frequency = float(data.get("random_event_frequency", 1.0))
	challenge_escalation = float(data.get("challenge_escalation", 1.0))
	recovery_rate = float(data.get("recovery_rate", 1.0))
