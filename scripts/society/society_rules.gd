class_name SocietyRules
extends RefCounted
## Society System formulas (docs/rules/Medieval_Dominion_Society_System.md §3, §5, §10).
## All attributes are integers 0..100; the same formulas are used everywhere.

const BORN_WITH: Array[String] = ["strength", "speed", "technical", "intellect", "resilience"]
const LEARNED_OR_CULTURAL: Array[String] = ["literacy", "knowledge", "religiousness"]
const FARM_MULTIPLIER: Dictionary = {"SPRING": 0.5, "SUMMER": 1.0, "AUTUMN": 2.25, "WINTER": 0.25}


static func inherit(father: PersonData, mother: PersonData, rng: RandomNumberGenerator) -> Dictionary:
	## Born-with attributes from both parents: 50 + 0.9 * (mix - 50) + noise(sd 10), clamped 1..100.
	var result: Dictionary = {}
	for key in BORN_WITH:
		var mix := lerpf(father.attr(key), mother.attr(key), rng.randf())
		var value := 50.0 + 0.9 * (mix - 50.0) + rng.randfn(0.0, 10.0)
		result[key] = clampi(roundi(value), 1, 100)
	return result


static func age_factor(age: int) -> float:
	if age < 14:
		return 0.0
	if age < 18:
		return 0.5
	if age < 55:
		return 1.0
	return 0.7


static func aptitude(person: PersonData, job: JobDefinition) -> float:
	## 0.5 .. 1.5 from the weighted attributes of the job.
	var score := 0.0
	for key in job.weights:
		score += person.attr(str(key)) * float(job.weights[key])
	return 0.5 + score / 100.0


static func job_output(person: PersonData, job: JobDefinition, satisfaction: float) -> float:
	## Output per season = base * aptitude * skill * age * mood * modifiers.
	if job.base_output <= 0.0:
		return 0.0
	var apt := aptitude(person, job)
	var skill := 1.0 + float(person.skills.get(job.id, 0.0)) / 200.0
	var mood := minf(1.0, 0.5 + satisfaction / 100.0)
	var result := job.base_output * apt * skill * age_factor(person.age) * mood
	if person.attr("religiousness") >= 70.0:
		result *= 0.95
	if person.pregnant:
		result *= 0.5
	return result


static func fit_stars(person: PersonData, job: JobDefinition) -> String:
	## Fit for the assignment panel: aptitude 0.5..1.5 mapped to 1..5 stars.
	if job == null:
		return ""
	var stars := clampi(roundi(aptitude(person, job) * 3.0), 1, 5)
	return "★".repeat(stars) + "☆".repeat(5 - stars)
