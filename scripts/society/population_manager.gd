class_name PopulationManager
extends Node
## Society MVP (M01): people, households, jobs, coins and the season cycle.
## Rules: docs/rules/Medieval_Dominion_Society_System.md and Medieval_Dominion_Design_Decisions.md.
## A person is data (PersonData); this manager runs the season settlement.

signal state_changed
signal season_processed(summary: Dictionary)

const JOB_PATHS: Array[String] = [
	"res://resources/jobs/farmer.tres",
	"res://resources/jobs/woodcutter.tres",
	"res://resources/jobs/quarryman.tres",
	"res://resources/jobs/builder.tres",
	"res://resources/jobs/guard.tres",
]
const JOB_ORDER: Array[StringName] = [&"farmer", &"woodcutter", &"quarryman", &"builder", &"guard"]

# Starting values (Society System §6)
const START_TREASURY := 100000          # 1000 coins in hundredths
const START_FOOD := 30.0
const START_WOOD := 8.0
const START_SATISFACTION := 70.0
const FOOD_PER_ADULT := 10.0
const FOOD_PER_CHILD := 5.0
const FIREWOOD_PER_SEASON := 1.0
const FIREWOOD_WINTER := 5.0
const SALES_TAX := 0.10
const RESOURCE_FEES: Dictionary = {"food": 20, "wood": 50, "stone": 100}   # hundredths per unit
const POPULATION_GOAL := 20

const MALE_NAMES: Array[String] = ["Aldric", "Bram", "Cedric", "Doran", "Edric", "Fulk", "Gareth", "Hugh"]
const FEMALE_NAMES: Array[String] = ["Alys", "Bera", "Celia", "Dana", "Edith", "Frida", "Greta", "Hilda"]
const FAMILY_LETTERS: Array[String] = ["A", "B", "C", "D"]

var rng := RandomNumberGenerator.new()
var persons: Dictionary = {}       # int id -> PersonData
var households: Dictionary = {}    # int id -> HouseholdData
var jobs: Dictionary = {}          # StringName -> JobDefinition
var treasury: Treasury = Treasury.new()
var market: Market = Market.new()
var next_person_id: int = 1
var next_household_id: int = 1
var last_summary: Dictionary = {}
var _last_year: int = -1


func setup(seed_value: int = 1, with_starting_stock: bool = true) -> void:
	rng.seed = seed_value
	persons.clear()
	households.clear()
	next_person_id = 1
	next_household_id = 1
	last_summary = {}
	_last_year = -1
	treasury = Treasury.new()
	treasury.open_account("treasury", START_TREASURY)
	treasury.open_account("trader", 0)
	market = Market.new()
	_load_jobs()
	for index in FAMILY_LETTERS.size():
		_create_founding_family(index, with_starting_stock)
	state_changed.emit()


func _load_jobs() -> void:
	jobs.clear()
	for path in JOB_PATHS:
		var job := load(path) as JobDefinition
		if job != null:
			jobs[job.id] = job


func _create_founding_family(index: int, with_starting_stock: bool) -> void:
	var household := HouseholdData.new()
	household.id = next_household_id
	next_household_id += 1
	household.name = "Family %s" % FAMILY_LETTERS[index]
	household.satisfaction = START_SATISFACTION
	household.house_level = 1
	treasury.open_account(_account(household.id), 0)
	if with_starting_stock:
		household.stock = {"food": START_FOOD, "wood": START_WOOD, "stone": 0.0}
	households[household.id] = household

	var husband := _create_founder(PersonData.Sex.MALE, MALE_NAMES[index], household.id)
	var wife := _create_founder(PersonData.Sex.FEMALE, FEMALE_NAMES[index], household.id)
	husband.partner_id = wife.id
	wife.partner_id = husband.id
	household.member_ids = [husband.id, wife.id]


func _create_founder(sex: PersonData.Sex, person_name: String, household_id: int) -> PersonData:
	var person := PersonData.new()
	person.id = next_person_id
	next_person_id += 1
	person.name = person_name
	person.sex = sex
	person.age = rng.randi_range(18, 25)
	person.household_id = household_id
	var attributes: Dictionary = {}
	for key in SocietyRules.BORN_WITH:
		attributes[key] = rng.randi_range(20, 80)
	attributes["literacy"] = rng.randi_range(0, 40)
	attributes["knowledge"] = rng.randi_range(10, 40)
	attributes["religiousness"] = rng.randi_range(0, 100)
	if sex == PersonData.Sex.MALE:
		attributes["strength"] = mini(100, int(attributes["strength"]) + 5)
	else:
		attributes["religiousness"] = mini(100, int(attributes["religiousness"]) + 5)
	person.attributes = attributes
	persons[person.id] = person
	return person


func _account(household_id: int) -> String:
	return "house_%d" % household_id


func household_of(person: PersonData) -> HouseholdData:
	return households.get(person.household_id)


func assign_job(person_id: int, job_id: StringName) -> bool:
	if not persons.has(person_id):
		return false
	if job_id != &"" and not jobs.has(job_id):
		return false
	var person: PersonData = persons[person_id]
	if person.job_id == job_id:
		return true
	person.job_id = job_id
	state_changed.emit()
	return true


func fit_stars(person: PersonData, job_id: StringName) -> String:
	if not jobs.has(job_id):
		return ""
	return SocietyRules.fit_stars(person, jobs[job_id])


func population() -> int:
	return persons.size()


func process_season(season_name: String, year: int) -> Dictionary:
	## Season settlement in the documented order:
	## production -> consumption -> sales, tax and fees -> wages -> satisfaction and skills.
	if year != _last_year:
		market.reset_year()
		_last_year = year
	treasury.season_label = "%d %s" % [year, season_name]
	var summary := {
		"season": season_name,
		"year": year,
		"production": {},
		"sales": {},
		"purchases": {},
		"wages": 0,
		"fees": 0,
		"tax": 0,
		"food_eaten": 0.0,
		"wood_burned": 0.0,
	}
	var extracted: Dictionary = {}    # household id -> {good: units}
	var shortages: Dictionary = {}    # household id -> {food: bool, wood: bool}
	var shortfall: Dictionary = {}    # household id -> {good: units}

	# 1. Production: goods are added to household stock; extracted amounts are recorded for fees.
	for person in persons.values():
		if person.job_id == &"" or not jobs.has(person.job_id):
			continue
		var job: JobDefinition = jobs[person.job_id]
		var household := household_of(person)
		if household == null or job.product == &"":
			continue
		var good := String(job.product)
		var amount := SocietyRules.job_output(person, job, household.satisfaction)
		if job.id == &"farmer":
			amount *= float(SocietyRules.FARM_MULTIPLIER.get(season_name, 1.0))
		household.stock[good] = float(household.stock.get(good, 0.0)) + amount
		var ex: Dictionary = extracted.get(household.id, {})
		ex[good] = float(ex.get(good, 0.0)) + amount
		extracted[household.id] = ex
		summary["production"][good] = float(summary["production"].get(good, 0.0)) + amount

	# 2. Consumption: 10 food per adult, 5 per child; 1 firewood per house, 5 in winter.
	for household in households.values():
		var food_need := 0.0
		for member_id in household.member_ids:
			var person: PersonData = persons[member_id]
			food_need += FOOD_PER_ADULT if person.is_adult() else FOOD_PER_CHILD
		var wood_need := FIREWOOD_WINTER if season_name == "WINTER" else FIREWOOD_PER_SEASON
		var food_used := minf(float(household.stock.get("food", 0.0)), food_need)
		household.stock["food"] = float(household.stock.get("food", 0.0)) - food_used
		summary["food_eaten"] = float(summary["food_eaten"]) + food_used
		var wood_used := minf(float(household.stock.get("wood", 0.0)), wood_need)
		household.stock["wood"] = float(household.stock.get("wood", 0.0)) - wood_used
		summary["wood_burned"] = float(summary["wood_burned"]) + wood_used
		var food_short := food_need - food_used
		var wood_short := wood_need - wood_used
		shortages[household.id] = {"food": food_short > 0.0001, "wood": wood_short > 0.0001}
		var sf: Dictionary = {}
		if food_short > 0.0001:
			sf["food"] = food_short
		if wood_short > 0.0001:
			sf["wood"] = wood_short
		shortfall[household.id] = sf

	# 3. Sales to the trader, sales tax and resource fees on extracted goods.
	for household in households.values():
		var revenue := 0
		for good in ["food", "wood", "stone"]:
			var offered := float(household.stock.get(good, 0.0))
			if offered <= 0.0001:
				continue
			var sold := market.sell_to_trader(_account(household.id), good, offered, treasury)
			if float(sold["units"]) > 0.0:
				household.stock[good] = offered - float(sold["units"])
				revenue += int(sold["revenue"])
				summary["sales"][good] = float(summary["sales"].get(good, 0.0)) + float(sold["units"])
		if revenue > 0:
			var tax := roundi(revenue * SALES_TAX)
			if tax > 0 and treasury.transfer(_account(household.id), "treasury", tax, "sales_tax"):
				summary["tax"] = int(summary["tax"]) + tax
		var ex: Dictionary = extracted.get(household.id, {})
		for good in ex:
			var fee := roundi(float(ex[good]) * float(RESOURCE_FEES[good]))
			if fee > 0 and treasury.transfer(_account(household.id), "treasury", fee, "resource_fee"):
				summary["fees"] = int(summary["fees"]) + fee

	# 4. Wages (and loan repayments in M02).
	for person in persons.values():
		if person.job_id == &"" or not jobs.has(person.job_id):
			continue
		var job: JobDefinition = jobs[person.job_id]
		if job.wage <= 0:
			continue
		var household := household_of(person)
		if household == null:
			continue
		if treasury.transfer("treasury", _account(household.id), job.wage, "wage"):
			summary["wages"] = int(summary["wages"]) + job.wage

	# Households buy missing food and firewood from the trader after receiving income.
	for household in households.values():
		var sf: Dictionary = shortfall.get(household.id, {})
		for good in sf:
			var bought := market.buy_from_trader(_account(household.id), good, float(sf[good]), treasury)
			if float(bought["units"]) > 0.0:
				household.stock[good] = float(household.stock.get(good, 0.0)) + float(bought["units"])
				summary["purchases"][good] = float(summary["purchases"].get(good, 0.0)) + float(bought["units"])

	# 5. Satisfaction, job skill and literacy updates.
	_update_satisfaction(season_name, shortages)
	_update_skills()

	summary["treasury"] = treasury.balance("treasury")
	summary["household_coins"] = {}
	for household in households.values():
		summary["household_coins"][household.id] = treasury.balance(_account(household.id))
	last_summary = summary
	season_processed.emit(summary)
	state_changed.emit()
	return summary


func _update_satisfaction(season_name: String, shortages: Dictionary) -> void:
	var has_guard := false
	for person in persons.values():
		if person.job_id == &"guard":
			has_guard = true
			break
	for household in households.values():
		var target := 70.0
		var short: Dictionary = shortages.get(household.id, {})
		if short.get("food", false):
			target -= 30.0
		if short.get("wood", false) and season_name == "WINTER":
			target -= 15.0
		if household.member_ids.size() > household.capacity():
			target -= 10.0
		var idle_adults := 0
		var devout := false
		for member_id in household.member_ids:
			var person: PersonData = persons[member_id]
			if person.is_adult() and person.job_id == &"":
				idle_adults += 1
			if person.attr("religiousness") >= 70.0:
				devout = true
			var partner: PersonData = persons.get(person.partner_id)
			if partner != null and partner.household_id == household.id:
				if absf(person.attr("religiousness") - partner.attr("religiousness")) > 50.0:
					target -= 10.0
		target -= 5.0 * idle_adults
		if devout:
			target -= 10.0    # no church built yet
		if has_guard:
			target += 5.0
		household.satisfaction = clampf(
			household.satisfaction + (target - household.satisfaction) * 0.25, 0.0, 100.0)


func _update_skills() -> void:
	for person in persons.values():
		if person.job_id == &"" or not jobs.has(person.job_id):
			continue
		var gain: float = 2.0 + float(person.attr("intellect")) / 25.0
		person.skills[person.job_id] = minf(100.0, float(person.skills.get(person.job_id, 0.0)) + gain)
