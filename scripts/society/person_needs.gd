class_name PersonNeeds
extends RefCounted
## Personal needs and condition rules (Closed Living Economy §5.3-5.4, §13.1, S8).
## Needs are stored on PersonData and updated once per season from the ration share,
## fuel, clothing and housing the person actually had; the daily routine only shows them.
## Pure static helpers so the UI, settlement and tests share one definition.

## Work output penalty starts only when a survival need is badly unmet, so a well-fed,
## rested, warm person always works at exactly 1.0 (the seasonal economy baseline).
const HUNGER_PENALTY_START := 50.0
const FATIGUE_PENALTY_START := 60.0
const WARMTH_PENALTY_START := 20.0
const HEALTH_PENALTY_START := 50.0
const HEALTH_DEATH_START := 80.0

const HUNGER_WORK_PENALTY := 0.35
const FATIGUE_WORK_PENALTY := 0.15
const WARMTH_WORK_PENALTY := 0.20
const HEALTH_WORK_PENALTY := 0.35
const MIN_WORK_FACTOR := 0.25

const SATISFACTION_HUNGER_WEIGHT := 0.45
const SATISFACTION_FATIGUE_WEIGHT := 0.15
const SATISFACTION_WARMTH_WEIGHT := 0.30
const SATISFACTION_HEALTH_WEIGHT := 0.35
const SATISFACTION_SOCIAL_WEIGHT := 0.15
const SATISFACTION_CLOTHING_PENALTY := 8.0


static func work_factor(person: PersonData) -> float:
	## Seasonal output multiplier from unmet needs; exactly 1.0 when all needs are in range.
	var factor := 1.0
	if person.hunger > HUNGER_PENALTY_START:
		factor -= (person.hunger - HUNGER_PENALTY_START) / (100.0 - HUNGER_PENALTY_START) * HUNGER_WORK_PENALTY
	if person.fatigue > FATIGUE_PENALTY_START:
		factor -= (person.fatigue - FATIGUE_PENALTY_START) / (100.0 - FATIGUE_PENALTY_START) * FATIGUE_WORK_PENALTY
	if person.warmth < WARMTH_PENALTY_START:
		factor -= (WARMTH_PENALTY_START - person.warmth) / WARMTH_PENALTY_START * WARMTH_WORK_PENALTY
	if person.health < HEALTH_PENALTY_START:
		factor -= (HEALTH_PENALTY_START - person.health) / HEALTH_PENALTY_START * HEALTH_WORK_PENALTY
	return clampf(factor, MIN_WORK_FACTOR, 1.0)


static func satisfaction(person: PersonData, clothing_ok: bool = true) -> float:
	## Personal satisfaction 0..100 from food security, rest, warmth, health, social contact
	## and clothing (Closed Living Economy §13.1). Not a shopping score.
	var score := 100.0
	score -= person.hunger * SATISFACTION_HUNGER_WEIGHT
	score -= person.fatigue * SATISFACTION_FATIGUE_WEIGHT
	score -= (100.0 - person.warmth) * SATISFACTION_WARMTH_WEIGHT
	score -= (100.0 - person.health) * SATISFACTION_HEALTH_WEIGHT
	score -= (100.0 - person.social_need) * SATISFACTION_SOCIAL_WEIGHT
	if not clothing_ok:
		score -= SATISFACTION_CLOTHING_PENALTY
	return clampf(score, 0.0, 100.0)


static func death_chance_modifier(person: PersonData) -> float:
	## Extra seasonal death risk when health has fallen below HEALTH_DEATH_START;
	## a healthy person (health 100) has no modifier, so the baseline chance is unchanged.
	if person.health >= HEALTH_DEATH_START:
		return 0.0
	return (HEALTH_DEATH_START - person.health) / 100.0 * 0.20
