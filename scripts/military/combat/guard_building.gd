class_name GuardBuilding
extends Resource
## Guard building level (Character Behaviour System §6): training places, skill cap and cost
## per trainee per season. L1 watch platform, L2 watchtower, L3 keep.

@export var level: int = 1
@export var display_name: String = ""
## Trainees the building can hold at once.
@export var places: int = 2
## Highest combat skill a trainee can reach here (30 / 60 / 90).
@export var skill_cap: float = 30.0
## Cost per trainee per season in hundredths of a coin (10 / 20 / 30 coins).
@export var cost_per_trainee: int = 1000
