class_name PopulationManager
extends Node
## Society and family simulation (M01 + M02).
## Rules: docs/rules/Medieval_Dominion_Society_System.md,
## docs/rules/Medieval_Dominion_Family_and_Generational_System.md,
## docs/rules/Medieval_Dominion_Design_Decisions.md.
## People are data (PersonData); this manager runs the season settlement and family events.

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

# Family and household rules (Society System §4, §8; Family System §7, §10)
const ADULT_AGE := 18
const MIN_WORK_AGE := 14
const ELDER_AGE := 55
const MAX_BIRTHS_PER_COUPLE := 6
const CONCEPTION_CHANCE := 0.15
const CONCEPTION_MIN_SATISFACTION := 40.0
const PARTNER_MAX_RELIGIOUSNESS_GAP := 70.0
const PARTNER_PENALTY_RELIGIOUSNESS_GAP := 50.0
const FOOD_RESERVE_SEASONS := 2.0
const NEW_HOUSE_WOOD_COST := 40.0
const NEW_HOUSE_STONE_COST := 20.0
const NEWCOMER_CHANCE := 0.25
const NEWCOMER_MIN_SATISFACTION := 60.0
const LEAVE_SATISFACTION := 20.0
const LEAVE_SEASONS := 2

const MALE_NAMES: Array[String] = ["Aldric", "Bram", "Cedric", "Doran", "Edric", "Fulk", "Gareth", "Hugh"]
const FEMALE_NAMES: Array[String] = ["Alys", "Bera", "Celia", "Dana", "Edith", "Frida", "Greta", "Hilda"]
const FAMILY_LETTERS: Array[String] = ["A", "B", "C", "D"]

var rng := RandomNumberGenerator.new()
var persons: Dictionary = {}       # int id -> PersonData (dead ancestors stay for the family tree)
var households: Dictionary = {}    # int id -> HouseholdData (active households only)
var families: Dictionary = {}      # int id -> {"id": int, "name": String}
var jobs: Dictionary = {}          # StringName -> JobDefinition
var treasury: Treasury = Treasury.new()
var market: Market = Market.new()
var loans: Dictionary = {}         # household id -> {"principal": int, "recalled": bool}
var vacant_houses: Array[int] = [] # house levels of empty houses
var closed_household_ids: Array[int] = []
var next_person_id: int = 1
var next_household_id: int = 1
var next_family_id: int = 1
var newcomer_counter: int = 0
var has_church: bool = false
var has_school: bool = false
var has_healer: bool = false
var last_summary: Dictionary = {}
var _last_year: int = -1


func setup(seed_value: int = 1, with_starting_stock: bool = true) -> void:
	rng.seed = seed_value
	persons.clear()
	households.clear()
	families.clear()
	loans.clear()
	vacant_houses.clear()
	closed_household_ids.clear()
	next_person_id = 1
	next_household_id = 1
	next_family_id = 1
	newcomer_counter = 0
	has_church = false
	has_school = false
	has_healer = false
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


func _new_family(family_name: String) -> int:
	var family_id := next_family_id
	next_family_id += 1
	families[family_id] = {"id": family_id, "name": family_name}
	return family_id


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

	var family_id := _new_family("Family %s" % FAMILY_LETTERS[index])
	var husband := _create_adult(PersonData.Sex.MALE, MALE_NAMES[index], household.id, family_id, 18, 25)
	var wife := _create_adult(PersonData.Sex.FEMALE, FEMALE_NAMES[index], household.id, family_id, 18, 25)
	husband.partner_id = wife.id
	wife.partner_id = husband.id
	household.member_ids = [husband.id, wife.id]


func _create_adult(sex: PersonData.Sex, person_name: String, household_id: int,
		family_id: int, min_age: int, max_age: int) -> PersonData:
	var person := PersonData.new()
	person.id = next_person_id
	next_person_id += 1
	person.name = person_name
	person.sex = sex
	person.age = rng.randi_range(min_age, max_age)
	person.household_id = household_id
	person.family_id = family_id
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


func population() -> int:
	var count := 0
	for person in persons.values():
		if person.alive and not person.departed:
			count += 1
	return count


func living_members(household: HouseholdData) -> Array[PersonData]:
	var result: Array[PersonData] = []
	if household == null:
		return result
	for member_id in household.member_ids:
		var person: PersonData = persons.get(member_id)
		if person != null and person.alive:
			result.append(person)
	return result


func children_of(person_id: int) -> Array[PersonData]:
	## All recorded children (alive or dead) of a person.
	var result: Array[PersonData] = []
	for person in persons.values():
		if person.father_id == person_id or person.mother_id == person_id:
			result.append(person)
	return result


func couple_births(father_id: int, mother_id: int) -> int:
	## Children ever born to the couple, including deceased children (Family System §7.1).
	var count := 0
	for person in persons.values():
		if person.father_id == father_id and person.mother_id == mother_id:
			count += 1
	return count


func food_need_of(household: HouseholdData) -> float:
	var need := 0.0
	for member_id in household.member_ids:
		var person: PersonData = persons.get(member_id)
		if person == null:
			continue
		need += FOOD_PER_ADULT if person.is_adult() else FOOD_PER_CHILD
	return need


func reserve_food(household: HouseholdData) -> float:
	return food_need_of(household) * FOOD_RESERVE_SEASONS


func reserve_wood() -> float:
	return FIREWOOD_WINTER


func has_worker(job_id: StringName) -> bool:
	for person in persons.values():
		if person.alive and person.job_id == job_id:
			return true
	return false


func assign_job(person_id: int, job_id: StringName) -> bool:
	if not persons.has(person_id):
		return false
	if job_id != &"" and not jobs.has(job_id):
		return false
	var person: PersonData = persons[person_id]
	if not person.alive or person.departed:
		return false
	if job_id != &"" and person.age < MIN_WORK_AGE:
		return false    # 0-13: no work; 14-17 apprentice at 0.5 output via age factor
	if person.job_id == job_id:
		return true
	person.job_id = job_id
	state_changed.emit()
	return true


func fit_stars(person: PersonData, job_id: StringName) -> String:
	if not jobs.has(job_id):
		return ""
	return SocietyRules.fit_stars(person, jobs[job_id])


# ------------------------------------------------------------------ partnerships and households

func _are_siblings(a: PersonData, b: PersonData) -> bool:
	if a.id == b.id:
		return false
	if a.father_id >= 0 and a.father_id == b.father_id:
		return true
	if a.mother_id >= 0 and a.mother_id == b.mother_id:
		return true
	return false


func are_close_relatives(a: PersonData, b: PersonData) -> bool:
	## Parent-child, siblings and first cousins are blocked by default.
	if a.father_id == b.id or a.mother_id == b.id or b.father_id == a.id or b.mother_id == a.id:
		return true
	if _are_siblings(a, b):
		return true
	for pa in [a.father_id, a.mother_id]:
		if pa < 0 or not persons.has(pa):
			continue
		for pb in [b.father_id, b.mother_id]:
			if pb < 0 or pa == pb or not persons.has(pb):
				continue
			if _are_siblings(persons[pa], persons[pb]):
				return true
	return false


func propose_partnership(a_id: int, b_id: int) -> Dictionary:
	## The player proposes; refused only for close kin, age under 18, or religiousness gap over 70.
	if not persons.has(a_id) or not persons.has(b_id) or a_id == b_id:
		return {"accepted": false, "reason": "unknown person"}
	var a: PersonData = persons[a_id]
	var b: PersonData = persons[b_id]
	if not a.alive or not b.alive or a.departed or b.departed:
		return {"accepted": false, "reason": "not alive"}
	if a.age < ADULT_AGE or b.age < ADULT_AGE:
		return {"accepted": false, "reason": "under age"}
	if a.sex == b.sex:
		return {"accepted": false, "reason": "same sex"}
	if a.partner_id >= 0 or b.partner_id >= 0:
		return {"accepted": false, "reason": "already partnered"}
	if are_close_relatives(a, b):
		return {"accepted": false, "reason": "close kin"}
	if absf(a.attr("religiousness") - b.attr("religiousness")) > PARTNER_MAX_RELIGIOUSNESS_GAP:
		return {"accepted": false, "reason": "religiousness gap"}
	a.partner_id = b.id
	b.partner_id = a.id
	var family_id := _new_family("%s & %s" % [a.name, b.name])
	a.family_id = family_id
	b.family_id = family_id
	state_changed.emit()
	return {"accepted": true, "reason": ""}


func move_into_household(person_id: int, household_id: int) -> bool:
	if not persons.has(person_id) or not households.has(household_id):
		return false
	var person: PersonData = persons[person_id]
	var target: HouseholdData = households[household_id]
	if not person.alive or person.departed:
		return false
	if person.household_id == household_id:
		return true
	if target.member_ids.size() >= target.capacity():
		return false
	var old: HouseholdData = households.get(person.household_id)
	if old != null:
		old.member_ids.erase(person_id)
	person.household_id = household_id
	target.member_ids.append(person_id)
	if old != null and old.member_ids.is_empty():
		_close_household(old, "household_closure", null)
	state_changed.emit()
	return true


func leave_parent_home(person_id: int, target_household_id: int) -> bool:
	## A grown child moving to a new household takes 20% of the family savings (Society System §4).
	if not persons.has(person_id) or not households.has(target_household_id):
		return false
	var person: PersonData = persons[person_id]
	if not person.alive or person.departed:
		return false
	var old: HouseholdData = households.get(person.household_id)
	var target: HouseholdData = households[target_household_id]
	if old != null and old.id != target.id and old.member_ids.size() > 1:
		_starting_support(old, target)
	return move_into_household(person_id, target_household_id)


func _starting_support(from_household: HouseholdData, to_household: HouseholdData) -> void:
	var from_account := _account(from_household.id)
	var to_account := _account(to_household.id)
	var coins := treasury.balance(from_account)
	if coins > 0:
		var gift := coins / 5
		if gift > 0:
			treasury.transfer(from_account, to_account, gift, "starting_support")
	for good in ["food", "wood"]:
		var amount := float(from_household.stock.get(good, 0.0))
		if amount > 0.0:
			var part := amount * 0.2
			from_household.stock[good] = amount - part
			to_household.stock[good] = float(to_household.stock.get(good, 0.0)) + part


func build_new_house() -> int:
	## New house: 40 wood + 20 stone (140 coins of materials) + builder work, paid by the treasury.
	## Returns the new household id or -1 when the village cannot build.
	var cost := int(NEW_HOUSE_WOOD_COST) * int(Market.PRICES["wood"])
	cost += int(NEW_HOUSE_STONE_COST) * int(Market.PRICES["stone"])
	if not has_worker(&"builder"):
		return -1
	if treasury.balance("treasury") < cost:
		return -1
	if not treasury.transfer("treasury", "trader", cost, "house_materials"):
		return -1
	var household := HouseholdData.new()
	household.id = next_household_id
	next_household_id += 1
	household.name = "Family %d" % household.id
	household.house_level = 1
	household.satisfaction = START_SATISFACTION
	treasury.open_account(_account(household.id), 0)
	households[household.id] = household
	state_changed.emit()
	return household.id


# ------------------------------------------------------------------ loans

func lend_to_household(household_id: int, amount: int) -> bool:
	if not households.has(household_id) or amount <= 0:
		return false
	if not treasury.transfer("treasury", _account(household_id), amount, "loan"):
		return false
	var loan: Dictionary = loans.get(household_id, {"principal": 0, "recalled": false})
	loan["principal"] = int(loan["principal"]) + amount
	loans[household_id] = loan
	state_changed.emit()
	return true


func call_in_loan(household_id: int, amount: int = -1) -> bool:
	## Call in all or part of a loan; unpaid debt stays and takes half of future income.
	if not households.has(household_id) or not loans.has(household_id):
		return false
	var loan: Dictionary = loans[household_id]
	var principal := int(loan.get("principal", 0))
	if principal <= 0:
		return false
	loan["recalled"] = true
	var target := principal if amount < 0 else mini(amount, principal)
	var account := _account(household_id)
	var pay := mini(target, treasury.balance(account))
	if pay > 0 and treasury.transfer(account, "treasury", pay, "loan_repayment"):
		loan["principal"] = principal - pay
	state_changed.emit()
	return true


func loan_principal(household_id: int) -> int:
	return int(loans.get(household_id, {}).get("principal", 0))


# ------------------------------------------------------------------ season settlement

func process_season(season_name: String, year: int) -> Dictionary:
	## Season settlement: production -> consumption -> sales, tax, fees -> wages and loans
	## -> satisfaction and skills -> aging, births, deaths and arrivals.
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
		"loan_repayments": 0,
		"food_eaten": 0.0,
		"wood_burned": 0.0,
	}
	var extracted: Dictionary = {}    # household id -> {good: units}
	var shortages: Dictionary = {}    # household id -> {food: bool, wood: bool}
	var shortfall: Dictionary = {}    # household id -> {good: units}
	var season_income: Dictionary = {}  # household id -> hundredths (sales + wages)

	# 1. Production: goods are added to household stock; extracted amounts are recorded for fees.
	for person in persons.values():
		if not person.alive or person.departed:
			continue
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
		var food_need := food_need_of(household)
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

	# 3. Sales of surplus above the household reserve, sales tax and resource fees.
	for household in households.values():
		var revenue := 0
		for good in ["food", "wood", "stone"]:
			var keep := 0.0
			if good == "food":
				keep = reserve_food(household)
			elif good == "wood":
				keep = reserve_wood()
			var offered := maxf(0.0, float(household.stock.get(good, 0.0)) - keep)
			if offered <= 0.0001:
				continue
			var sold := market.sell_to_trader(_account(household.id), good, offered, treasury)
			if float(sold["units"]) > 0.0:
				household.stock[good] = float(household.stock.get(good, 0.0)) - float(sold["units"])
				revenue += int(sold["revenue"])
				summary["sales"][good] = float(summary["sales"].get(good, 0.0)) + float(sold["units"])
		if revenue > 0:
			season_income[household.id] = int(season_income.get(household.id, 0)) + revenue
			var tax := roundi(revenue * SALES_TAX)
			if tax > 0 and treasury.transfer(_account(household.id), "treasury", tax, "sales_tax"):
				summary["tax"] = int(summary["tax"]) + tax
		var ex: Dictionary = extracted.get(household.id, {})
		for good in ex:
			var fee := roundi(float(ex[good]) * float(RESOURCE_FEES[good]))
			if fee > 0 and treasury.transfer(_account(household.id), "treasury", fee, "resource_fee"):
				summary["fees"] = int(summary["fees"]) + fee

	# 4. Wages and loan repayments.
	for person in persons.values():
		if not person.alive or person.departed:
			continue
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
			season_income[household.id] = int(season_income.get(household.id, 0)) + job.wage
	for household_id in loans.keys():
		var loan: Dictionary = loans[household_id]
		if not loan.get("recalled", false) or int(loan.get("principal", 0)) <= 0:
			continue
		if not households.has(household_id):
			continue
		var account := _account(household_id)
		var income := int(season_income.get(household_id, 0))
		var pay := mini(int(loan["principal"]), mini(income / 2, treasury.balance(account)))
		if pay > 0 and treasury.transfer(account, "treasury", pay, "loan_repayment"):
			loan["principal"] = int(loan["principal"]) - pay
			summary["loan_repayments"] = int(summary["loan_repayments"]) + pay

	# Households buy missing food and firewood from the trader after receiving income.
	for household in households.values():
		var sf: Dictionary = shortfall.get(household.id, {})
		for good in sf:
			var bought := market.buy_from_trader(_account(household.id), good, float(sf[good]), treasury)
			if float(bought["units"]) > 0.0:
				household.stock[good] = float(household.stock.get(good, 0.0)) + float(bought["units"])
				summary["purchases"][good] = float(summary["purchases"].get(good, 0.0)) + float(bought["units"])

	# 5. Satisfaction, job skill and literacy updates (families may leave below 20 for two seasons).
	_update_satisfaction(season_name, shortages, summary)
	_update_skills()

	# 6. Aging, births, deaths and arrivals.
	_update_population(season_name, shortages, summary)

	summary["treasury"] = treasury.balance("treasury")
	summary["household_coins"] = {}
	for household in households.values():
		summary["household_coins"][household.id] = treasury.balance(_account(household.id))
	summary["population"] = population()
	last_summary = summary
	season_processed.emit(summary)
	state_changed.emit()
	return summary


func _update_satisfaction(season_name: String, shortages: Dictionary, summary: Dictionary) -> void:
	var has_guard := has_worker(&"guard")
	var leaving: Array[HouseholdData] = []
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
				if absf(person.attr("religiousness") - partner.attr("religiousness")) > PARTNER_PENALTY_RELIGIOUSNESS_GAP:
					target -= 10.0
		target -= 5.0 * idle_adults
		if devout and not has_church:
			target -= 10.0
		if has_guard:
			target += 5.0
		if has_school:
			target += 5.0
		if has_healer:
			target += 5.0
		var loan: Dictionary = loans.get(household.id, {})
		if loan.get("recalled", false) and int(loan.get("principal", 0)) > 0:
			target -= 15.0
		household.satisfaction = clampf(
			household.satisfaction + (target - household.satisfaction) * 0.25, 0.0, 100.0)
		if household.satisfaction < LEAVE_SATISFACTION:
			household.low_mood_seasons += 1
			if household.low_mood_seasons >= LEAVE_SEASONS:
				leaving.append(household)
		else:
			household.low_mood_seasons = 0
	for household in leaving:
		_household_leaves(household, summary)


func _update_skills() -> void:
	for person in persons.values():
		if not person.alive or person.departed:
			continue
		if person.job_id == &"" or not jobs.has(person.job_id):
			continue
		var gain: float = 2.0 + float(person.attr("intellect")) / 25.0
		person.skills[person.job_id] = minf(100.0, float(person.skills.get(person.job_id, 0.0)) + gain)


func _household_leaves(household: HouseholdData, summary: Dictionary) -> void:
	## Family leaves the village below 20 satisfaction for two seasons (Society System §8).
	for member_id in household.member_ids:
		var member: PersonData = persons.get(member_id)
		if member != null and member.alive:
			member.alive = false
			member.departed = true
			member.job_id = &""
			member.household_id = -1
	_close_household(household, "household_departure", summary)


# ------------------------------------------------------------------ population: aging, births, deaths, arrivals

func _update_population(season_name: String, shortages: Dictionary, summary: Dictionary) -> void:
	# Aging: one year per season (Design Decisions §1).
	for person in persons.values():
		if person.alive and not person.departed:
			person.age += 1
	# Births from pregnancies carried through the season.
	for person in persons.values().duplicate():
		if person.alive and person.pregnant:
			person.pregnant = false
			_give_birth(person, summary)
	# Conceptions.
	for person in persons.values():
		if not person.alive or person.departed or person.pregnant:
			continue
		if person.sex == PersonData.Sex.FEMALE and can_conceive(person):
			if rng.randf() < CONCEPTION_CHANCE:
				person.pregnant = true
	# Deaths.
	for person in persons.values().duplicate():
		if not person.alive or person.departed:
			continue
		var chance := death_chance(person, season_name, shortages)
		if chance > 0.0 and rng.randf() < chance:
			_kill_person(person, summary)
	# Newcomers move into empty houses when average satisfaction is 60 or more.
	_arrivals(summary)


func can_conceive(woman: PersonData) -> bool:
	## 15% per season when woman 18-40, house has room, one season of food stored, satisfaction 40+.
	if woman == null or not woman.alive or woman.departed or woman.pregnant:
		return false
	if woman.sex != PersonData.Sex.FEMALE:
		return false
	if woman.age < ADULT_AGE or woman.age > 40:
		return false
	if woman.partner_id < 0 or not persons.has(woman.partner_id):
		return false
	var partner: PersonData = persons[woman.partner_id]
	if not partner.alive or partner.departed or partner.sex == woman.sex:
		return false
	if partner.household_id != woman.household_id:
		return false
	if couple_births(partner.id, woman.id) >= MAX_BIRTHS_PER_COUPLE:
		return false
	var household := household_of(woman)
	if household == null:
		return false
	if household.member_ids.size() >= household.capacity():
		return false
	if float(household.stock.get("food", 0.0)) < food_need_of(household):
		return false
	if household.satisfaction < CONCEPTION_MIN_SATISFACTION:
		return false
	return true


func _give_birth(mother: PersonData, summary: Dictionary) -> void:
	var father: PersonData = null
	if mother.partner_id >= 0 and persons.has(mother.partner_id):
		var candidate: PersonData = persons[mother.partner_id]
		if candidate.alive:
			father = candidate
	var child := _create_child(mother, father)
	var household := household_of(mother)
	if household != null:
		household.member_ids.append(child.id)
		child.household_id = household.id
	summary["births"] = int(summary.get("births", 0)) + 1


func _create_child(mother: PersonData, father: PersonData) -> PersonData:
	var child := PersonData.new()
	child.id = next_person_id
	next_person_id += 1
	child.sex = PersonData.Sex.MALE if rng.randi() % 2 == 0 else PersonData.Sex.FEMALE
	child.age = 0
	child.alive = true
	child.mother_id = mother.id
	child.father_id = father.id if father != null else -1
	child.household_id = mother.household_id
	child.family_id = father.family_id if father != null else mother.family_id
	if child.sex == PersonData.Sex.MALE:
		child.name = MALE_NAMES[rng.randi() % MALE_NAMES.size()]
	else:
		child.name = FEMALE_NAMES[rng.randi() % FEMALE_NAMES.size()]

	var attributes: Dictionary = {}
	if father != null:
		var inherited := SocietyRules.inherit(father, mother, rng)
		for key in inherited:
			attributes[key] = inherited[key]
	else:
		for key in SocietyRules.BORN_WITH:
			attributes[key] = rng.randi_range(20, 80)
	# Religiousness: 0.6 same-sex parent + 0.4 other parent +/- 10, plus 5 for girls.
	var same_parent := mother
	var other_parent := mother
	if father != null:
		if child.sex == PersonData.Sex.MALE:
			same_parent = father
			other_parent = mother
		else:
			same_parent = mother
			other_parent = father
	var religious := 0.6 * same_parent.attr("religiousness") + 0.4 * other_parent.attr("religiousness")
	religious += rng.randf_range(-10.0, 10.0)
	if child.sex == PersonData.Sex.FEMALE:
		religious += 5.0
	attributes["religiousness"] = clampi(roundi(religious), 0, 100)
	if child.sex == PersonData.Sex.MALE:
		attributes["strength"] = mini(100, int(attributes.get("strength", 50)) + 5)
	attributes["literacy"] = 0
	attributes["knowledge"] = 0
	child.attributes = attributes
	persons[child.id] = child
	return child


func death_chance(person: PersonData, season_name: String, shortages: Dictionary = {}) -> float:
	## From age 55: (age - 54)% per season; hunger, cold raise it, a healer lowers it.
	if not person.alive or person.departed or person.age < ELDER_AGE:
		return 0.0
	var chance := float(person.age - 54) / 100.0
	var household := household_of(person)
	if household != null:
		var short: Dictionary = shortages.get(household.id, {})
		if short.get("food", false):
			chance += 0.05
		if season_name == "WINTER" and short.get("wood", false):
			chance += 0.05
	if has_healer:
		chance -= 0.02
	return clampf(chance, 0.0, 1.0)


func _kill_person(person: PersonData, summary: Dictionary) -> void:
	if not person.alive:
		return
	person.alive = false
	person.job_id = &""
	person.pregnant = false
	var household := household_of(person)
	if household != null:
		household.member_ids.erase(person.id)
	var partner: PersonData = null
	if person.partner_id >= 0 and persons.has(person.partner_id):
		partner = persons[person.partner_id]
	var has_surviving_partner := (partner != null and partner.alive and partner.household_id == person.household_id)
	if has_surviving_partner:
		partner.partner_id = -1    # widowed; keeps the home and the money
	person.partner_id = -1
	if not has_surviving_partner:
		_settle_estate(household, person, summary)
	summary["deaths"] = int(summary.get("deaths", 0)) + 1
	if household != null:
		_after_death_household(household, summary)


func _settle_estate(household: HouseholdData, deceased: PersonData, summary: Dictionary) -> void:
	## When both partners are gone: pay debts, then split equally among all children.
	## Minors' shares stay in the family home; no heirs -> treasury.
	if household == null:
		return
	var account := _account(household.id)
	var loan: Dictionary = loans.get(household.id, {})
	var principal := int(loan.get("principal", 0))
	if principal > 0:
		var pay := mini(principal, treasury.balance(account))
		if pay > 0 and treasury.transfer(account, "treasury", pay, "loan_repayment"):
			loan["principal"] = principal - pay
	var estate := treasury.balance(account)
	if estate <= 0:
		return
	var heirs: Array[PersonData] = []
	for person in persons.values():
		if person.alive and not person.departed and (person.father_id == deceased.id or person.mother_id == deceased.id):
			heirs.append(person)
	if heirs.is_empty():
		if treasury.transfer(account, "treasury", estate, "inheritance_treasury"):
			summary["inheritance_to_treasury"] = int(summary.get("inheritance_to_treasury", 0)) + estate
		return
	heirs.sort_custom(func(a: PersonData, b: PersonData) -> bool: return a.id < b.id)
	var count := heirs.size()
	var base := estate / count
	var remainder := estate % count
	for index in count:
		var heir: PersonData = heirs[index]
		var share := base + (1 if index < remainder else 0)
		if share <= 0:
			continue
		summary["inheritances"] = int(summary.get("inheritances", 0)) + share
		var target: HouseholdData = households.get(heir.household_id)
		if target != null and target.id != household.id:
			treasury.transfer(account, _account(target.id), share, "inheritance")


func _after_death_household(household: HouseholdData, summary: Dictionary) -> void:
	var living := living_members(household)
	if living.is_empty():
		_close_household(household, "household_closure", summary)
		return
	var has_adult := false
	for member in living:
		if member.is_adult():
			has_adult = true
			break
	if has_adult:
		return
	# Orphaned minors stay in the family home with a relative guardian, else the government.
	household.orphaned = true
	var guardian: PersonData = null
	for minor in living:
		for candidate in persons.values():
			if candidate.alive and not candidate.departed and candidate.is_adult() and _are_siblings(candidate, minor):
				guardian = candidate
				break
		if guardian != null:
			break
	if guardian != null:
		household.guardian_kind = "relative"
		household.guardian_id = guardian.id
	else:
		household.guardian_kind = "government"
		household.guardian_id = -1


func _close_household(household: HouseholdData, reason: String, summary) -> void:
	if not households.has(household.id):
		return
	var account := _account(household.id)
	var leftover := treasury.balance(account)
	if leftover > 0:
		treasury.transfer(account, "treasury", leftover, reason)
	household.stock = {"food": 0.0, "wood": 0.0, "stone": 0.0}
	household.member_ids.clear()
	vacant_houses.append(household.house_level)
	closed_household_ids.append(household.id)
	households.erase(household.id)
	if summary != null:
		summary["closed_households"] = int(summary.get("closed_households", 0)) + 1


func _arrivals(summary: Dictionary) -> void:
	if vacant_houses.is_empty() or households.is_empty():
		return
	var total := 0.0
	for household in households.values():
		total += household.satisfaction
	var average := total / float(households.size())
	if average < NEWCOMER_MIN_SATISFACTION:
		return
	if rng.randf() >= NEWCOMER_CHANCE:
		return
	var level: int = vacant_houses.pop_back()
	newcomer_counter += 1
	var household := HouseholdData.new()
	household.id = next_household_id
	next_household_id += 1
	household.name = "Newcomers %d" % newcomer_counter
	household.house_level = level
	household.satisfaction = START_SATISFACTION
	household.stock = {"food": START_FOOD, "wood": START_WOOD, "stone": 0.0}
	treasury.open_account(_account(household.id), 0)
	households[household.id] = household
	var family_id := _new_family("Family %d" % household.id)
	var husband := _create_adult(PersonData.Sex.MALE,
		MALE_NAMES[rng.randi() % MALE_NAMES.size()], household.id, family_id, 18, 30)
	var wife := _create_adult(PersonData.Sex.FEMALE,
		FEMALE_NAMES[rng.randi() % FEMALE_NAMES.size()], household.id, family_id, 18, 30)
	husband.partner_id = wife.id
	wife.partner_id = husband.id
	household.member_ids = [husband.id, wife.id]
	summary["arrivals"] = int(summary.get("arrivals", 0)) + 1


# ------------------------------------------------------------------ save / load

func to_dict() -> Dictionary:
	var person_list: Array = []
	for person in persons.values():
		person_list.append({
			"id": person.id,
			"name": person.name,
			"sex": int(person.sex),
			"age": person.age,
			"attributes": person.attributes.duplicate(true),
			"skills": person.skills.duplicate(true),
			"job_id": String(person.job_id),
			"pregnant": person.pregnant,
			"household_id": person.household_id,
			"family_id": person.family_id,
			"father_id": person.father_id,
			"mother_id": person.mother_id,
			"partner_id": person.partner_id,
			"alive": person.alive,
			"departed": person.departed,
		})
	var household_list: Array = []
	for household in households.values():
		household_list.append({
			"id": household.id,
			"name": household.name,
			"member_ids": household.member_ids.duplicate(),
			"stock": household.stock.duplicate(true),
			"satisfaction": household.satisfaction,
			"house_level": household.house_level,
			"orphaned": household.orphaned,
			"guardian_kind": household.guardian_kind,
			"guardian_id": household.guardian_id,
			"low_mood_seasons": household.low_mood_seasons,
		})
	var loan_list: Dictionary = {}
	for household_id in loans:
		loan_list[household_id] = loans[household_id].duplicate()
	return {
		"persons": person_list,
		"households": household_list,
		"families": families.duplicate(true),
		"loans": loan_list,
		"vacant_houses": vacant_houses.duplicate(),
		"closed_household_ids": closed_household_ids.duplicate(),
		"next_person_id": next_person_id,
		"next_household_id": next_household_id,
		"next_family_id": next_family_id,
		"newcomer_counter": newcomer_counter,
		"last_year": _last_year,
		"treasury_accounts": treasury.accounts.duplicate(),
		"trader_bought": market.trader_bought.duplicate(),
		"rng_state": str(rng.state),
		"flags": {"has_church": has_church, "has_school": has_school, "has_healer": has_healer},
	}


func from_dict(data: Dictionary) -> void:
	persons.clear()
	households.clear()
	families.clear()
	loans.clear()
	vacant_houses.clear()
	closed_household_ids.clear()
	_load_jobs()
	for raw in data.get("persons", []):
		var person := PersonData.new()
		person.id = int(raw["id"])
		person.name = str(raw.get("name", ""))
		person.sex = int(raw.get("sex", 0))
		person.age = int(raw.get("age", 0))
		var attrs: Dictionary = {}
		for key in raw.get("attributes", {}):
			attrs[str(key)] = int(raw["attributes"][key])
		person.attributes = attrs
		var skill_map: Dictionary = {}
		for key in raw.get("skills", {}):
			skill_map[StringName(str(key))] = float(raw["skills"][key])
		person.skills = skill_map
		person.job_id = StringName(str(raw.get("job_id", "")))
		person.pregnant = bool(raw.get("pregnant", false))
		person.household_id = int(raw.get("household_id", -1))
		person.family_id = int(raw.get("family_id", -1))
		person.father_id = int(raw.get("father_id", -1))
		person.mother_id = int(raw.get("mother_id", -1))
		person.partner_id = int(raw.get("partner_id", -1))
		person.alive = bool(raw.get("alive", true))
		person.departed = bool(raw.get("departed", false))
		persons[person.id] = person
	for raw in data.get("households", []):
		var household := HouseholdData.new()
		household.id = int(raw["id"])
		household.name = str(raw.get("name", ""))
		var ids: Array[int] = []
		for member_id in raw.get("member_ids", []):
			ids.append(int(member_id))
		household.member_ids = ids
		var stock: Dictionary = {}
		for good in raw.get("stock", {}):
			stock[str(good)] = float(raw["stock"][good])
		household.stock = {"food": float(stock.get("food", 0.0)),
			"wood": float(stock.get("wood", 0.0)), "stone": float(stock.get("stone", 0.0))}
		household.satisfaction = float(raw.get("satisfaction", START_SATISFACTION))
		household.house_level = int(raw.get("house_level", 1))
		household.orphaned = bool(raw.get("orphaned", false))
		household.guardian_kind = str(raw.get("guardian_kind", ""))
		household.guardian_id = int(raw.get("guardian_id", -1))
		household.low_mood_seasons = int(raw.get("low_mood_seasons", 0))
		households[household.id] = household
	for key in data.get("families", {}):
		var family_raw: Dictionary = data["families"][key]
		families[int(key)] = {"id": int(family_raw.get("id", int(key))), "name": str(family_raw.get("name", ""))}
	for key in data.get("loans", {}):
		var loan_raw: Dictionary = data["loans"][key]
		loans[int(key)] = {"principal": int(loan_raw.get("principal", 0)),
			"recalled": bool(loan_raw.get("recalled", false))}
	for level in data.get("vacant_houses", []):
		vacant_houses.append(int(level))
	for closed_id in data.get("closed_household_ids", []):
		closed_household_ids.append(int(closed_id))
	next_person_id = int(data.get("next_person_id", 1))
	next_household_id = int(data.get("next_household_id", 1))
	next_family_id = int(data.get("next_family_id", 1))
	newcomer_counter = int(data.get("newcomer_counter", 0))
	_last_year = int(data.get("last_year", -1))
	treasury = Treasury.new()
	for account_id in data.get("treasury_accounts", {}):
		treasury.open_account(str(account_id), int(data["treasury_accounts"][account_id]))
	market = Market.new()
	for good in data.get("trader_bought", {}):
		market.trader_bought[str(good)] = float(data["trader_bought"][good])
	var flags: Dictionary = data.get("flags", {})
	has_church = bool(flags.get("has_church", false))
	has_school = bool(flags.get("has_school", false))
	has_healer = bool(flags.get("has_healer", false))
	var saved_state := int(str(data.get("rng_state", "0")))
	if saved_state != 0:
		rng.state = saved_state
	state_changed.emit()
