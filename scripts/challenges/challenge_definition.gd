class_name ChallengeDefinition
extends Resource
## Data-driven challenge definition (Challenge System §4, §5, §7, §8).
## One .tres per challenge in res://resources/challenges/.

@export var challenge_id: StringName = &""
@export var title: String = ""
@export var description: String = ""
## One of the eight official categories: ENVIRONMENTAL, ECONOMIC, SOCIAL, ECOLOGICAL,
## MILITARY_SECURITY, PRODUCTION_INFRASTRUCTURE, POLITICAL, EXPANSION.
@export var category: StringName = &"ECONOMIC"
## "SIMULATION" (detected from world state) or "RANDOM" (rolled with eligibility).
@export var event_kind: StringName = &"SIMULATION"
## Positive events (good harvest, trader caravan) are opportunities, not pressure.
@export var positive: bool = false
@export var weight: float = 1.0
@export var cooldown_seasons: int = 2
@export var max_concurrent: int = 1
## Eligibility gates for random events (0 / empty = no restriction).
@export var min_population: int = 0
@export var seasons: Array[StringName] = []
@export var weather: Array[StringName] = []
@export var min_treasury: int = 0
## Region restrictions: regions this event may occur in (empty = any region).
@export var regions: Array[StringName] = []
## Conflict rules: definitions that cannot be active at the same time as this one
## (checked in both directions before a random event or chain child is spawned).
@export var conflicts: Array[StringName] = []
## Systems and entities this challenge touches (shown on the dashboard, §11).
@export var affected_systems: Array[StringName] = []
## Management suggestion shown on the dashboard (§11).
@export var suggestion: String = ""
## Player responses: {id, label, cost, food_per_household, wood_per_household,
## severity_delta, resolve}.
@export var responses: Array[Dictionary] = []
## Child challenge spawned when this challenge reaches chain_severity ("" = none).
@export var chain_child_id: StringName = &""
@export var chain_severity: int = 3
## Seasons an unresolved instance fades after (auto resolution).
@export var auto_resolve_seasons: int = 2
## Failure category this challenge feeds ("" = none).
@export var failure_category: StringName = &""
@export var failure_severity: int = 3
