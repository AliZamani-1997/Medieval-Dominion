class_name HouseholdData
extends RefCounted
## Runtime state of one household (Society System §4, §6; Family System §11).

var id: int = 0
var name: String = ""
var member_ids: Array[int] = []
## Stock in resource units: food, wood, stone.
var stock: Dictionary = {"food": 0.0, "wood": 0.0, "stone": 0.0}
var satisfaction: float = 70.0
## 1..3 -> capacity 5 / 6 / 8 residents.
var house_level: int = 1
## Orphan care: "relative" with guardian_id, or "government" (guardian_id -1).
var orphaned: bool = false
var guardian_kind: String = ""
var guardian_id: int = -1
var low_mood_seasons: int = 0
## Living standard tier 1..5 (Closed Living Economy §12).
var living_standard: int = 1
## Structural condition of the house, 0..1.
var house_condition: float = 1.0


func capacity() -> int:
	const CAPACITY := {1: 5, 2: 6, 3: 8}
	return int(CAPACITY.get(house_level, 5))
