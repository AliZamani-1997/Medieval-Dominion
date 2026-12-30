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
const ITEM_PATHS: Array[String] = [
	"res://resources/items/clothing_tunic.tres",
	"res://resources/items/clothing_shoes.tres",
	"res://resources/items/clothing_cloak.tres",
	"res://resources/items/clothing_cap.tres",
	"res://resources/items/tool_axe.tres",
	"res://resources/items/tool_pickaxe.tres",
	"res://resources/items/tool_hoe.tres",
	"res://resources/items/tool_hammer.tres",
	"res://resources/items/furniture_bed.tres",
	"res://resources/items/furniture_blanket.tres",
	"res://resources/items/furniture_pot.tres",
	"res://resources/items/furniture_chest.tres",
]
const CLOTHING_SLOTS: Array[String] = [
	"BODY_CLOTHING", "OUTER_CLOTHING", "FOOTWEAR", "HEADWEAR", "GLOVES", "ACCESSORY",
]
const TOOL_REPAIR_WOOD := 2.0
const TOOL_BROKEN_THRESHOLD := 0.05
const TOOL_REPAIR_THRESHOLD := 0.3
const CLOTHING_USABLE_THRESHOLD := 0.2
## Comfort goods are only bought when the household still keeps this many seasons of food money.
const COMFORT_SAVINGS_BUFFER_SEASONS := 2.0
const MISSING_TOOL_EFFICIENCY := 0.5
const COMFORT_FIXTURES: Array[StringName] = [
	&"furniture_bed", &"furniture_pot", &"furniture_blanket", &"furniture_chest",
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
const POPULATION_GOALS: Array[int] = [20, 50]

# Character Behaviour System (docs/rules/Medieval_Dominion_Character_Behaviour_System.md §7, §9):
# the life chronicle keeps the latest entries per person and for the village.
const MAX_CHRONICLE_PERSON := 40
const MAX_CHRONICLE_VILLAGE := 200

# S6 public services (Society System §2, §8): one-time treasury payment to the trader for
# materials and labour, in hundredths of a coin (starting balance values).
const SERVICE_COSTS: Dictionary = {&"school": 15000, &"church": 12000, &"healer": 10000}
const SERVICE_ORDER: Array[StringName] = [&"school", &"church", &"healer"]
const SCHOOL_MIN_AGE := 6
const LITERATE_GUARDIAN_THRESHOLD := 50.0
const HOME_LITERACY_GAIN := 2.0
const SCHOOL_KNOWLEDGE_GAIN := 3.0
const WORK_KNOWLEDGE_GAIN := 1.0
const CHURCH_MIN_AGE := 6
const CHURCH_RELIGIOUSNESS_GAIN := 1.0

# S7 representative day (Closed Living Economy §6.3, §6.4; Design Decisions §1): the season's
# food ration leaves household stock at day start and is eaten at three meals.
const MEAL_SHARES: Dictionary = {"BREAKFAST": 0.4, "MIDDAY_MEAL": 0.3, "HOME": 0.3}
const PACKED_MEAL_SHARE := 0.3
# S7 spoilage: stored food above the household storage spoils at season end (recorded loss).
const FOOD_STORAGE_BASE := 60.0
const FOOD_STORAGE_PER_HOUSE_LEVEL := 30.0
const FOOD_STORAGE_CHEST_BONUS := 20.0
const FOOD_SPOILAGE_RATE := 0.10

# S8 house condition and maintenance (Closed Living Economy §9.3, §4.2 priority 3):
# every house loses condition each season; the household repairs it with wood and coins
# before lower-priority spending. Housing quality feeds the living-standard tiers.
const HOUSE_CONDITION_DECAY := 0.02
const HOUSE_CONDITION_WINTER_MULTIPLIER := 1.5
const HOUSE_CONDITION_CROWDED_DECAY := 0.01
const HOUSE_REPAIR_THRESHOLD := 0.75
const HOUSE_REPAIR_WOOD := 1.0
const HOUSE_REPAIR_COST := 500          # 5.00 coins in hundredths
const HOUSE_REPAIR_GAIN := 0.15
const HOUSING_TIER_MINIMUMS: Dictionary = {3: 50.0, 4: 70.0, 5: 85.0}

# S8 personal needs (Closed Living Economy §5.3-5.4, §13.1): seasonal targets that needs
# move toward by a fixed share, so values change gradually and stay deterministic.
const NEED_ADJUST_RATE := 0.5
const SOCIAL_ADJUST_RATE := 0.25
const WINTER_NO_FUEL_WARMTH_LOSS := 50.0
const COLD_SEASON_NO_FUEL_WARMTH_LOSS := 35.0
const NO_CLOAK_WARMTH_LOSS := 15.0
const NO_BODY_CLOTHING_WARMTH_LOSS := 10.0
const HOUSE_CONDITION_WARMTH_LOSS := 20.0
const WORKER_FATIGUE_TARGET := 25.0
const IDLE_FATIGUE_TARGET := 10.0
const HUNGRY_FATIGUE_BONUS := 15.0
const COLD_FATIGUE_BONUS := 10.0
const ELDER_FATIGUE_BONUS := 5.0
const HEALTH_RECOVERY_BASE := 4.0
const HEALTH_RECOVERY_HEALER_BONUS := 2.0
const SOCIAL_TARGET_BASE := 70.0
const SOCIAL_TARGET_PARTNER_HOME := 15.0
const SOCIAL_TARGET_CHURCH := 10.0
const SOCIAL_TARGET_CHILD := 5.0
const SOCIAL_TARGET_ALONE := -15.0
const COLD_SEASONS: Array[String] = ["AUTUMN", "WINTER"]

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
var items: Dictionary = {}         # int instance id -> ItemInstance (durable goods)
var item_definitions: Dictionary = {}  # StringName -> ItemDefinition
var next_item_id: int = 1
var current_phase: String = ""     # visual daily phase name
var _schedule_key: String = ""     # finer activity slice (phase + HOME sub-slice)
var vacant_houses: Array[int] = [] # house levels of empty houses
var closed_household_ids: Array[int] = []
var next_person_id: int = 1
var next_household_id: int = 1
var next_family_id: int = 1
var newcomer_counter: int = 0
var has_church: bool = false
var has_school: bool = false
var has_healer: bool = false
var day_label: String = ""         # "%d %s" of the representative day whose ration is allocated
var day_food: Dictionary = {}      # household id -> {"need": float, "taken": float}
var spoilage_records: Array[Dictionary] = []
var house_repair_records: Array[Dictionary] = []
## S4 buyer order: government purchases of building materials (families first, then trader).
var government_purchase_records: Array[Dictionary] = []
var last_summary: Dictionary = {}
var _last_year: int = -1
## Optional MilitaryManager attached for service effects (M04); null keeps M01-M03 behaviour.
var military = null
## Optional AnimalManager attached for work animals (S9): a plow cow raises farm output.
var animals = null
## Optional BehaviourManager attached (Character Behaviour System): work share and season hooks.
var behaviour = null
## Optional CombatManager attached (Character Behaviour System §5): wound recovery hook.
var combat = null
## Optional TrainingManager attached (Character Behaviour System §6): trainee work share hook.
var training = null
## Season of the representative day in progress (SPRING, SUMMER, AUTUMN, WINTER).
var current_season: String = "SPRING"
## Life chronicle of the village (latest entries; per-person entries live on PersonData).
var village_chronicle: Array[Dictionary] = []


func attach_behaviour(manager) -> void:
	## Connects the Character Behaviour System: work share in production, season-end hooks.
	behaviour = manager


func schedule_key() -> String:
	## Finer activity slice (phase + HOME sub-slice); the behaviour layer refreshes on change.
	return _schedule_key


func attach_military(manager) -> void:
	## Connects the Soldier System: work availability, wages, season hooks, death/departure.
	military = manager


func attach_animals(manager) -> void:
	## Connects the Animal System: working animals owned by a household add a job bonus.
	animals = manager


func attach_combat(manager) -> void:
	## Connects the combat layer: battle wound recovery at season end.
	combat = manager


func attach_training(manager) -> void:
	## Connects guard training: trainees keep half work share; season-end skill gains.
	training = manager


func setup(seed_value: int = 1, with_starting_stock: bool = true) -> void:
	rng.seed = seed_value
	persons.clear()
	households.clear()
	families.clear()
	loans.clear()
	items.clear()
	vacant_houses.clear()
	closed_household_ids.clear()
	next_person_id = 1
	next_household_id = 1
	next_family_id = 1
	next_item_id = 1
	current_phase = ""
	newcomer_counter = 0
	has_church = false
	has_school = false
	has_healer = false
	day_label = ""
	day_food.clear()
	spoilage_records.clear()
	village_chronicle.clear()
	current_season = "SPRING"
	last_summary = {}
	_last_year = -1
	treasury = Treasury.new()
	treasury.open_account("treasury", START_TREASURY)
	treasury.open_account("trader", 0)
	market = Market.new()
	_load_jobs()
	_load_items()
	for index in FAMILY_LETTERS.size():
		_create_founding_family(index, with_starting_stock)
	state_changed.emit()


func _load_jobs() -> void:
	jobs.clear()
	for path in JOB_PATHS:
		var job := load(path) as JobDefinition
		if job != null:
			jobs[job.id] = job


func _load_items() -> void:
	item_definitions.clear()
	for path in ITEM_PATHS:
		var item_def := load(path) as ItemDefinition
		if item_def != null:
			item_definitions[item_def.item_id] = item_def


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
	person.spirit = START_SATISFACTION
	persons[person.id] = person
	refresh_personal_satisfaction(person)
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


func population_goal() -> int:
	## Optional milestone for the HUD: 20 people first, then 50 (Society System §9).
	return POPULATION_GOALS[0] if population() < POPULATION_GOALS[0] else POPULATION_GOALS[1]


# ------------------------------------------------------------------ S6 public services

func service_open(service_id: StringName) -> bool:
	match service_id:
		&"church":
			return has_church
		&"school":
			return has_school
		&"healer":
			return has_healer
	return false


func service_cost(service_id: StringName) -> int:
	return int(SERVICE_COSTS.get(service_id, 0))


func open_service(service_id: StringName) -> Dictionary:
	## Government builds and opens a public service: one payment from the treasury to the
	## trader covers materials and labour. Returns {"ok": bool, "reason": String, "cost": int}.
	if not SERVICE_COSTS.has(service_id):
		return {"ok": false, "reason": "unknown service", "cost": 0}
	if service_open(service_id):
		return {"ok": false, "reason": "already open", "cost": 0}
	var cost := service_cost(service_id)
	if treasury.balance("treasury") < cost:
		return {"ok": false, "reason": "insufficient treasury", "cost": cost}
	if not treasury.transfer("treasury", "trader", cost, "service_%s" % str(service_id)):
		return {"ok": false, "reason": "transfer failed", "cost": cost}
	match service_id:
		&"church":
			has_church = true
		&"school":
			has_school = true
		&"healer":
			has_healer = true
	state_changed.emit()
	return {"ok": true, "reason": "", "cost": cost}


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
	if job_id != &"" and military != null and military.is_professional_active(person_id):
		return false    # professional soldiers are unavailable for civilian work
	if person.job_id == job_id:
		return true
	if person.job_id != &"" and not person.former_jobs.has(person.job_id):
		person.former_jobs.append(person.job_id)
	person.job_id = job_id
	var job_label := "an idle villager"
	if job_id != &"" and jobs.has(job_id):
		job_label = "a %s" % (jobs[job_id] as JobDefinition).display_name
	record_chronicle(person.id, "job", "%s became %s" % [person.name, job_label])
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
	record_chronicle(a.id, "partnership", "%s and %s were partnered" % [a.name, b.name])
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
		# Clothes and tools carried by the person move with them (ownership follows custody).
		for inst in items.values():
			if inst.custodian_person_id == person_id and inst.owner_id == old.id:
				inst.owner_id = household_id
	person.household_id = household_id
	target.member_ids.append(person_id)
	if old != null and old.member_ids.is_empty():
		_close_household(old, "household_closure", null)
	elif old != null:
		_refresh_care_arrangement(old)
	_refresh_care_arrangement(target)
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
	## New house: 40 wood + 20 stone (140 coins of materials) + builder work, paid by the
	## treasury. Buyer order (Society System §6): the government buys building materials from
	## the families' surplus first (fixed market price, sales tax applies), then the remainder
	## from the trader. Returns the new household id or -1 when the village cannot build.
	var cost := int(NEW_HOUSE_WOOD_COST) * int(Market.PRICES["wood"])
	cost += int(NEW_HOUSE_STONE_COST) * int(Market.PRICES["stone"])
	if not has_worker(&"builder"):
		return -1
	if treasury.balance("treasury") < cost:
		return -1
	var purchase := _government_buy_materials({"wood": NEW_HOUSE_WOOD_COST, "stone": NEW_HOUSE_STONE_COST})
	if int(purchase["cost"]) != cost:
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


func _government_buy_materials(materials: Dictionary) -> Dictionary:
	## Society System §6 buyer order, second buyer: the government buys building materials from
	## the families' surplus above their reserve at the fixed market price first, then only the
	## remainder from the trader. Family sales pay the usual 10% sales tax; every transfer is a
	## ledger entry and the purchase is recorded in government_purchase_records.
	var from_families: Dictionary = {}
	var from_trader: Dictionary = {}
	var spent := 0
	var tax_total := 0
	var family_ids: Array[int] = []
	for household_id in households:
		family_ids.append(int(household_id))
	family_ids.sort()
	for good in materials:
		var need := float(materials[good])
		var price := int(Market.PRICES.get(good, 0))
		if price <= 0 or need <= 0.0001:
			continue
		for seller_id in family_ids:
			if need <= 0.0001:
				break
			var seller: HouseholdData = households[seller_id]
			var keep := 0.0
			if good == "food":
				keep = reserve_food(seller)
			elif good == "wood":
				keep = reserve_wood()
			var offered := maxf(0.0, float(seller.stock.get(good, 0.0)) - keep)
			var units := minf(need, offered)
			if units <= 0.0001:
				continue
			var cost := roundi(units * float(price))
			if cost <= 0 or not treasury.transfer("treasury", _account(seller_id), cost, "government_purchase"):
				continue
			seller.stock[good] = maxf(0.0, float(seller.stock.get(good, 0.0)) - units)
			need -= units
			spent += cost
			from_families[good] = float(from_families.get(good, 0.0)) + units
			var tax := roundi(cost * SALES_TAX)
			if tax > 0 and treasury.transfer(_account(seller_id), "treasury", tax, "sales_tax"):
				tax_total += tax
		if need > 0.0001:
			var trader_cost := roundi(need * float(price))
			if treasury.transfer("treasury", "trader", trader_cost, "house_materials"):
				spent += trader_cost
				from_trader[good] = need
	var record := {
		"household_id": next_household_id,
		"from_families": from_families.duplicate(),
		"from_trader": from_trader.duplicate(),
		"cost": spent,
		"tax": tax_total,
	}
	government_purchase_records.append(record)
	if government_purchase_records.size() > 200:
		government_purchase_records = government_purchase_records.slice(government_purchase_records.size() - 200)
	return {"from_families": from_families, "from_trader": from_trader, "cost": spent, "tax": tax_total}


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


# ------------------------------------------------------------------ buyer order (S4)

func _surplus_offers(household: HouseholdData) -> Dictionary:
	## Units a household offers for sale this season: stock above its own reserve.
	var result: Dictionary = {}
	for good in ["food", "wood", "stone"]:
		var keep := 0.0
		if good == "food":
			keep = reserve_food(household)
		elif good == "wood":
			keep = reserve_wood()
		var offered := maxf(0.0, float(household.stock.get(good, 0.0)) - keep)
		if offered > 0.0001:
			result[good] = offered
	return result


func _family_purchase(buyer: HouseholdData, good: String, want: float, offers: Dictionary,
		family_revenue: Dictionary, summary: Dictionary) -> float:
	## Society System §6 buyer order, first buyer: a household with a shortfall buys from the
	## surplus other families offered above their reserve, at the fixed market price. The buyer
	## pays from its own account; money moves household -> household through the ledger and is
	## sale income of the seller (taxed with its other sales). Returns the units bought.
	var price := int(Market.PRICES.get(good, 0))
	if price <= 0 or want <= 0.0001:
		return 0.0
	var bought := 0.0
	var buyer_account := _account(buyer.id)
	var seller_ids: Array[int] = []
	for household_id in offers:
		seller_ids.append(int(household_id))
	seller_ids.sort()
	for seller_id in seller_ids:
		if seller_id == buyer.id:
			continue
		var house_offers: Dictionary = offers[seller_id]
		var available := float(house_offers.get(good, 0.0))
		if available <= 0.0001:
			continue
		var affordable := float(treasury.balance(buyer_account)) / float(price)
		var units := minf(minf(want - bought, available), affordable)
		if units <= 0.0001:
			break
		var cost := roundi(units * float(price))
		if cost <= 0 or not treasury.transfer(buyer_account, _account(seller_id), cost, "family_purchase"):
			continue
		var seller: HouseholdData = households.get(seller_id)
		if seller == null:
			continue
		seller.stock[good] = maxf(0.0, float(seller.stock.get(good, 0.0)) - units)
		buyer.stock[good] = float(buyer.stock.get(good, 0.0)) + units
		house_offers[good] = available - units
		offers[seller_id] = house_offers
		family_revenue[seller_id] = int(family_revenue.get(seller_id, 0)) + cost
		summary["family_sales"][good] = float(summary["family_sales"].get(good, 0.0)) + units
		bought += units
	return bought


# ------------------------------------------------------------------ season settlement

func process_season(season_name: String, year: int) -> Dictionary:
	## Season settlement: production -> consumption -> sales, tax, fees -> wages and loans
	## -> satisfaction and skills -> aging, births, deaths and arrivals.
	if year != _last_year:
		market.reset_year()
		_last_year = year
	current_season = season_name
	treasury.season_label = "%d %s" % [year, season_name]
	var summary := {
		"season": season_name,
		"year": year,
		"production": {},
		"sales": {},
		"family_sales": {},
		"family_purchases": {},
		"purchases": {},
		"wages": 0,
		"fees": 0,
		"tax": 0,
		"loan_repayments": 0,
		"bought": 0,
		"repairs": 0,
		"ambitions_granted": 0,
		"food_eaten": 0.0,
		"food_spoiled": 0.0,
		"wood_burned": 0.0,
		"house_repairs": 0,
		"house_condition_loss": 0.0,
	}
	var extracted: Dictionary = {}    # household id -> {good: units}
	var shortages: Dictionary = {}    # household id -> {food: bool, wood: bool}
	var shortfall: Dictionary = {}    # household id -> {good: units}
	var season_income: Dictionary = {}  # household id -> hundredths (sales + wages)
	var ration_shares: Dictionary = {}  # household id -> 0..1 share of the food need met today
	var fuel_ok: Dictionary = {}        # household id -> bool (firewood need met)

	# 0. The representative day's food ration leaves household stock at day start. When the
	#    clock already ran the day (begin_season) this is a no-op; otherwise allocate now,
	#    before production, so day-run (near) and settlement-only (far) households match.
	var label := "%d %s" % [year, season_name]
	if day_label != label:
		begin_season(season_name, year)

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
		amount *= tool_efficiency(person, job)
		# Unmet personal needs (hunger, exhaustion, cold, illness) reduce output; 1.0 when met.
		amount *= PersonNeeds.work_factor(person)
		# Character Behaviour System §3.1: work time lost to fighting, drill, sickness, refusal
		# or blocked waiting reduces output by the lost share (1.0 when nothing was lost).
		if behaviour != null:
			amount *= behaviour.work_share(person)
		if military != null:
			amount *= military.work_factor(person.id)
		# Guard training (§6): trainees keep half their work share; a drill day costs militia 0.2.
		if training != null:
			amount *= training.work_factor(person.id)
		if job.id == &"farmer":
			amount *= float(SocietyRules.FARM_MULTIPLIER.get(season_name, 1.0))
		if animals != null:
			amount *= 1.0 + animals.work_bonus(household.id, job.id)
		household.stock[good] = float(household.stock.get(good, 0.0)) + amount
		var ex: Dictionary = extracted.get(household.id, {})
		ex[good] = float(ex.get(good, 0.0)) + amount
		extracted[household.id] = ex
		summary["production"][good] = float(summary["production"].get(good, 0.0)) + amount

	# 2. Consumption: the ration allocated at day start (step 0) is finished here; firewood
	#    burns at settlement. The ration is counted exactly once, never charged twice.
	for household in households.values():
		var wood_need := FIREWOOD_WINTER if season_name == "WINTER" else FIREWOOD_PER_SEASON
		var wood_used := minf(float(household.stock.get("wood", 0.0)), wood_need)
		household.stock["wood"] = float(household.stock.get("wood", 0.0)) - wood_used
		summary["wood_burned"] = float(summary["wood_burned"]) + wood_used
		var food_info: Dictionary = day_food.get(household.id, {})
		var food_need := float(food_info.get("need", 0.0))
		var food_taken := float(food_info.get("taken", 0.0))
		ration_shares[household.id] = 1.0 if food_need <= 0.0001 else clampf(food_taken / food_need, 0.0, 1.0)
		fuel_ok[household.id] = wood_need - wood_used <= 0.0001
		var food_short := _finish_day(household, summary)
		var wood_short := wood_need - wood_used
		shortages[household.id] = {"food": food_short > 0.0001, "wood": wood_short > 0.0001}
		var sf: Dictionary = {}
		if food_short > 0.0001:
			sf["food"] = food_short
		if wood_short > 0.0001:
			sf["wood"] = wood_short
		shortfall[household.id] = sf
	day_label = ""
	day_food.clear()

	# 3. Surplus offers above the household reserve (Society System §6). Buyers come in order:
	#    other families, the government (building materials, bought in build_new_house), then
	#    the trader. Nothing is sold yet: wages are paid first so families can buy from each
	#    other with this season's income.
	var offers: Dictionary = {}
	for household in households.values():
		offers[household.id] = _surplus_offers(household)

	# 4. Wages.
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
	if military != null:
		military.pay_season_wages(treasury, summary)

	# 4a. Buyer order step 1 — other families: a household short of food or firewood buys from
	#     the surplus other families offered above their reserve, at the fixed market price.
	#     Money moves household -> household through the ledger and counts as sale income.
	var family_revenue: Dictionary = {}
	for buyer in households.values():
		var sf: Dictionary = shortfall.get(buyer.id, {})
		for good in sf:
			var want := float(sf[good])
			if want <= 0.0001:
				continue
			var units := _family_purchase(buyer, good, want, offers, family_revenue, summary)
			if units > 0.0:
				sf[good] = maxf(0.0, want - units)
				summary["purchases"][good] = float(summary["purchases"].get(good, 0.0)) + units
				summary["family_purchases"][good] = float(summary["family_purchases"].get(good, 0.0)) + units

	# 4b. Buyer order step 3 — the trader buys the remaining offers within its yearly limits.
	#     Sales tax (10%) and resource fees settle on the household's total sales revenue
	#     (family sales plus trader sales).
	for household in households.values():
		var revenue := int(family_revenue.get(household.id, 0))
		var house_offers: Dictionary = offers[household.id]
		for good in ["food", "wood", "stone"]:
			var offered := float(house_offers.get(good, 0.0))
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

	# 4c. Loan repayments: a recalled loan takes half of the season's income (sales + wages).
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

	# 4d. Buyer order step 3 — any shortfall left after the family purchases is bought from the
	#     trader with the household's remaining money.
	for household in households.values():
		var sf: Dictionary = shortfall.get(household.id, {})
		for good in sf:
			var want := float(sf[good])
			if want <= 0.0001:
				continue
			var bought := market.buy_from_trader(_account(household.id), good, want, treasury)
			if float(bought["units"]) > 0.0:
				household.stock[good] = float(household.stock.get(good, 0.0)) + float(bought["units"])
				summary["purchases"][good] = float(summary["purchases"].get(good, 0.0)) + float(bought["units"])

	# 4a. Stored food above the household storage capacity spoils (recorded loss).
	_apply_spoilage(season_name, year, summary)

	# 4b. Durable goods: wear, house decay, personal needs from this season's conditions
	#     (ration share, fuel, clothing worn during the season, house condition), then household
	#     purchases in priority order (clothing, housing maintenance, tools, comfort) and
	#     living standards from the state after purchases.
	_wear_items(summary)
	_decay_house_conditions(season_name, summary)
	_update_personal_needs(season_name, ration_shares, fuel_ok, summary)
	_household_purchases(season_name, summary)
	_refresh_all_personal_satisfaction()
	_update_living_standard(season_name)

	# 5. Satisfaction, job skill and literacy updates (families may leave below 20 for two seasons).
	_update_satisfaction(season_name, shortages, summary)
	_update_skills()

	# 6. Aging, births, deaths and arrivals.
	_update_population(season_name, shortages, summary)

	# 6a. Behaviour: spirit drift, ambitions, free job choice; per-day state resets.
	if behaviour != null:
		behaviour.on_season_ended(season_name, summary)

	# 6b. Military service: experience, skills, morale, fatigue, readiness and equipment wear.
	if military != null:
		military.process_season(season_name, year, summary)

	# 6c. Combat wounds recover over 1-2 seasons; guard training grants season gains and decay.
	if combat != null:
		combat.on_season_ended(season_name, year, summary)
	if training != null:
		training.on_season_ended(season_name, year, summary)

	summary["treasury"] = treasury.balance("treasury")
	summary["household_coins"] = {}
	for household in households.values():
		summary["household_coins"][household.id] = treasury.balance(_account(household.id))
	summary["population"] = population()
	summary["quality_of_life"] = village_quality_of_life()
	last_summary = summary
	season_processed.emit(summary)
	EventBus.shared().season_processed.emit(season_name, year, summary)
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
	## Season step 4: job skill, school and home literacy, knowledge and church drift (Society §3).
	for person in persons.values():
		if not person.alive or person.departed:
			continue
		_update_person_learning(person)


func _update_person_learning(person: PersonData) -> void:
	var intellect := person.attr("intellect")
	var working: bool = person.job_id != &"" and jobs.has(person.job_id)
	# Job skill grows by 2 + Intellect/25 per season; a youth paired with a parent or master
	# (Character Behaviour System §7) learns twice as fast.
	if working:
		var gain := 2.0 + intellect / 25.0
		if person.age >= MIN_WORK_AGE and person.age < ADULT_AGE and _has_master(person, person.job_id):
			gain *= 2.0
		person.skills[person.job_id] = minf(100.0, float(person.skills.get(person.job_id, 0.0)) + gain)
		_add_attribute(person, "knowledge", WORK_KNOWLEDGE_GAIN)
		if float(person.skills[person.job_id]) >= 90.0:
			var job: JobDefinition = jobs.get(person.job_id)
			award_title(person.id, "the %s" % (job.display_name if job != null else str(person.job_id).capitalize()))
	# Children and youths: school (ages 6-17 when not apprenticed) and a literate guardian at home.
	if person.age < ADULT_AGE:
		var in_school: bool = has_school and person.age >= SCHOOL_MIN_AGE \
			and (person.age < MIN_WORK_AGE or not working)
		if in_school:
			_add_attribute(person, "literacy", 5.0 + intellect / 20.0)
			_add_attribute(person, "knowledge", SCHOOL_KNOWLEDGE_GAIN)
		if _has_literate_guardian(person):
			_add_attribute(person, "literacy", HOME_LITERACY_GAIN)
	# Church attendance drifts religiousness upward from age 6.
	if has_church and person.age >= CHURCH_MIN_AGE:
		_add_attribute(person, "religiousness", CHURCH_RELIGIOUSNESS_GAIN)


func _parent_works_as(person: PersonData, job_id: StringName) -> bool:
	for parent_id in [person.father_id, person.mother_id]:
		var parent: PersonData = persons.get(parent_id)
		if parent != null and parent.alive and not parent.departed and parent.job_id == job_id:
			return true
	return false


func _has_master(person: PersonData, job_id: StringName) -> bool:
	## Master and apprentice (Character Behaviour System §7): a parent in the trade, or an
	## adult in the same household who holds the job with a higher skill, teaches the youth.
	if _parent_works_as(person, job_id):
		return true
	var household := household_of(person)
	if household == null:
		return false
	for member_id in household.member_ids:
		if member_id == person.id:
			continue
		var member: PersonData = persons.get(member_id)
		if member == null or not member.alive or member.departed or not member.is_adult():
			continue
		if member.job_id == job_id and float(member.skills.get(job_id, 0.0)) > float(person.skills.get(job_id, 0.0)):
			return true
	return false


func record_chronicle(person_id: int, event_type: String, text: String) -> void:
	## Life chronicle (Character Behaviour System §7, §9): per person (latest 40, older counted)
	## and for the village (latest 200). person_id < 0 records a village-only entry.
	var season_label := treasury.season_label if treasury.season_label != "" else day_label
	var entry := {"season": season_label, "type": event_type, "text": text}
	if person_id >= 0:
		var person: PersonData = persons.get(person_id)
		if person != null:
			person.chronicle.append(entry.duplicate())
			while person.chronicle.size() > MAX_CHRONICLE_PERSON:
				person.chronicle.remove_at(0)
				person.chronicle_older += 1
	village_chronicle.append(entry)
	while village_chronicle.size() > MAX_CHRONICLE_VILLAGE:
		village_chronicle.remove_at(0)


func award_title(person_id: int, title: String) -> bool:
	## Earned names (Character Behaviour System §7): "the Builder", "Wolfslayer".
	if title == "" or not persons.has(person_id):
		return false
	var person: PersonData = persons[person_id]
	if not person.alive or person.departed or person.titles.has(title):
		return false
	person.titles.append(title)
	record_chronicle(person.id, "title", "%s earned the name %s" % [person.name, title])
	return true


func _has_literate_guardian(person: PersonData) -> bool:
	## A parent or other adult household member with literacy 50+ teaches the children at home.
	var household: HouseholdData = household_of(person)
	if household == null:
		return false
	for member_id in household.member_ids:
		if member_id == person.id:
			continue
		var member: PersonData = persons.get(member_id)
		if member != null and member.alive and member.age >= ADULT_AGE \
				and member.attr("literacy") >= LITERATE_GUARDIAN_THRESHOLD:
			return true
	return false


func _add_attribute(person: PersonData, key: String, amount: float) -> void:
	if amount <= 0.0:
		return
	person.attributes[key] = clampi(roundi(float(person.attributes.get(key, 0)) + amount), 0, 100)


func _household_leaves(household: HouseholdData, summary: Dictionary) -> void:
	## Family leaves the village below 20 satisfaction for two seasons (Society System §8).
	for member_id in household.member_ids:
		var member: PersonData = persons.get(member_id)
		if member != null and member.alive:
			member.alive = false
			member.departed = true
			member.job_id = &""
			_release_person_items(member)
			if military != null:
				military.on_person_departed(member.id)
			member.household_id = -1
	record_chronicle(-1, "departure", "The %s family left the village" % household.name)
	_close_household(household, "household_departure", summary)


func _release_person_items(person: PersonData) -> void:
	## Return worn clothing and tools to the household store when a person dies or leaves.
	for slot_key in person.clothing_slots.keys():
		var item_id := int(person.clothing_slots[slot_key])
		if items.has(item_id):
			var inst: ItemInstance = items[item_id]
			if inst.custodian_person_id == person.id:
				inst.custodian_person_id = -1
				inst.equipped_slot = &""
	person.clothing_slots.clear()
	if person.tool_instance_id >= 0 and items.has(person.tool_instance_id):
		var tool: ItemInstance = items[person.tool_instance_id]
		if tool.custodian_person_id == person.id:
			tool.custodian_person_id = -1
			tool.equipped_slot = &""
	person.tool_instance_id = -1


# ------------------------------------------------------------------ population: aging, births, deaths, arrivals

func _update_population(season_name: String, shortages: Dictionary, summary: Dictionary) -> void:
	# Aging: one year per season (Design Decisions §1).
	for person in persons.values():
		if person.alive and not person.departed:
			person.age += 1
	for household in households.values():
		if household.orphaned:
			_refresh_care_arrangement(household)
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
	record_chronicle(child.id, "birth", "%s was born to %s%s" % [
		child.name, mother.name, (" and %s" % father.name) if father != null else ""])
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
	refresh_personal_satisfaction(child)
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
	# Poor health from chronic hunger, cold or exhaustion adds risk; health 100 adds nothing.
	chance += PersonNeeds.death_chance_modifier(person)
	return clampf(chance, 0.0, 1.0)


func _kill_person(person: PersonData, summary: Dictionary) -> void:
	if not person.alive:
		return
	person.alive = false
	record_chronicle(person.id, "death", "%s died at age %d" % [person.name, person.age])
	person.job_id = &""
	person.pregnant = false
	_release_person_items(person)
	if military != null:
		military.on_person_died(person.id)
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
	var heirs: Array[PersonData] = []
	for person in persons.values():
		if person.alive and not person.departed and (person.father_id == deceased.id or person.mother_id == deceased.id):
			heirs.append(person)
	if heirs.is_empty():
		if estate > 0 and treasury.transfer(account, "treasury", estate, "inheritance_treasury"):
			summary["inheritance_to_treasury"] = int(summary.get("inheritance_to_treasury", 0)) + estate
		return
	heirs.sort_custom(func(a: PersonData, b: PersonData) -> bool: return a.id < b.id)
	var count := heirs.size()
	if estate > 0:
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
	# Private food and fuel reserves are inherited too (Family System §12): while dependent
	# children still live in the home the stock stays there for their support; otherwise it is
	# split equally among the heirs (the first heir takes the float remainder).
	if not living_members(household).is_empty():
		return
	for good in ["food", "wood"]:
		var amount := float(household.stock.get(good, 0.0))
		if amount <= 0.0001:
			continue
		household.stock[good] = 0.0
		var share_amount := amount / float(count)
		for index in count:
			var heir: PersonData = heirs[index]
			var target: HouseholdData = households.get(heir.household_id)
			if target == null or target.id == household.id:
				continue
			var part := share_amount
			if index == 0:
				part += amount - share_amount * float(count)
			target.stock[good] = float(target.stock.get(good, 0.0)) + part


func _after_death_household(household: HouseholdData, summary: Dictionary) -> void:
	var living := living_members(household)
	if living.is_empty():
		_close_household(household, "household_closure", summary)
		return
	_refresh_care_arrangement(household)


func _refresh_care_arrangement(household: HouseholdData) -> void:
	## Minors left without an adult in the house get a relative guardian, else the government.
	if household == null or not households.has(household.id):
		return
	var living := living_members(household)
	if living.is_empty():
		return
	for member in living:
		if member.is_adult():
			household.orphaned = false
			household.guardian_kind = ""
			household.guardian_id = -1
			return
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
	# Process durable goods: custody items follow a living holder, the rest return to the market.
	for inst in items.values().duplicate():
		if inst.owner_id != household.id:
			continue
		if inst.custodian_person_id >= 0 and persons.has(inst.custodian_person_id):
			var holder: PersonData = persons[inst.custodian_person_id]
			if holder.alive and households.has(holder.household_id):
				inst.owner_id = holder.household_id
				continue
		market.return_item(String(inst.definition_id))
		items.erase(inst.instance_id)
	household.stock = {"food": 0.0, "wood": 0.0, "stone": 0.0}
	household.member_ids.clear()
	# No residents means no debtor: an unpaid loan beyond the estate is written off, never inherited.
	if loans.has(household.id):
		loans.erase(household.id)
		if summary != null:
			summary["debts_written_off"] = int(summary.get("debts_written_off", 0)) + 1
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
	record_chronicle(-1, "arrival", "A newcomer family (%s) settled in the village" % household.name)
	summary["arrivals"] = int(summary.get("arrivals", 0)) + 1


# ------------------------------------------------------------------ items, clothing, tools, living standards

func _new_item(definition_id: StringName, owner_id: int, condition: float = 1.0) -> int:
	var def: ItemDefinition = item_definitions.get(definition_id)
	if def == null:
		return -1
	var inst := ItemInstance.new()
	inst.instance_id = next_item_id
	next_item_id += 1
	inst.definition_id = definition_id
	inst.owner_type = "household"
	inst.owner_id = owner_id
	inst.condition = clampf(condition, 0.0, def.durability_max)
	inst.durability = def.durability_max
	inst.quality = 1.0
	items[inst.instance_id] = inst
	return inst.instance_id


func grant_item(household_id: int, definition_id: StringName, condition: float = 1.0) -> int:
	## Give a household a durable item directly (starting stock, gifts, tests).
	if not households.has(household_id):
		return -1
	var id := _new_item(definition_id, household_id, condition)
	if id >= 0:
		state_changed.emit()
	return id


func household_has_item(household_id: int, definition_id: StringName) -> bool:
	for inst in items.values():
		if inst.owner_id == household_id and inst.definition_id == definition_id:
			return true
	return false


func tool_efficiency(person: PersonData, job: JobDefinition) -> float:
	## Missing or broken required tool: reduced-efficiency work (Closed Living Economy §8.2).
	if job.required_tool == &"":
		return 1.0
	if person.tool_instance_id >= 0 and items.has(person.tool_instance_id):
		var inst: ItemInstance = items[person.tool_instance_id]
		if inst.definition_id == job.required_tool and inst.condition > TOOL_BROKEN_THRESHOLD:
			return 1.0
	return MISSING_TOOL_EFFICIENCY


func has_usable_tool(person: PersonData, tool_id: StringName) -> bool:
	if person.tool_instance_id < 0 or not items.has(person.tool_instance_id):
		return false
	var inst: ItemInstance = items[person.tool_instance_id]
	return inst.definition_id == tool_id and inst.condition > TOOL_BROKEN_THRESHOLD


func has_usable_clothing(person: PersonData, slot: StringName) -> bool:
	var key := String(slot)
	if not person.clothing_slots.has(key):
		return false
	var id := int(person.clothing_slots[key])
	if id < 0 or not items.has(id):
		return false
	var inst: ItemInstance = items[id]
	return inst.condition > CLOTHING_USABLE_THRESHOLD


func equip_clothing(person_id: int, instance_id: int) -> bool:
	if not persons.has(person_id) or not items.has(instance_id):
		return false
	var person: PersonData = persons[person_id]
	var inst: ItemInstance = items[instance_id]
	var def: ItemDefinition = item_definitions.get(inst.definition_id)
	if def == null or def.category != &"clothing" or def.slot == &"":
		return false
	if not person.alive or person.departed:
		return false
	if inst.owner_id != person.household_id:
		return false
	if inst.custodian_person_id >= 0 and inst.custodian_person_id != person_id:
		return false
	var slot_key := String(def.slot)
	if person.clothing_slots.has(slot_key):
		var old_id := int(person.clothing_slots[slot_key])
		if old_id != instance_id and items.has(old_id):
			var old: ItemInstance = items[old_id]
			if old.custodian_person_id == person_id:
				old.custodian_person_id = -1
			old.equipped_slot = &""
	inst.custodian_person_id = person_id
	inst.equipped_slot = def.slot
	person.clothing_slots[slot_key] = instance_id
	state_changed.emit()
	return true


func assign_tool(person_id: int, instance_id: int) -> bool:
	if not persons.has(person_id) or not items.has(instance_id):
		return false
	var person: PersonData = persons[person_id]
	var inst: ItemInstance = items[instance_id]
	var def: ItemDefinition = item_definitions.get(inst.definition_id)
	if def == null or def.category != &"tool":
		return false
	if not person.alive or person.departed:
		return false
	if inst.owner_id != person.household_id:
		return false
	if inst.custodian_person_id >= 0 and inst.custodian_person_id != person_id:
		return false    # one tool, one custodian: never duplicated
	if person.tool_instance_id >= 0 and person.tool_instance_id != instance_id and items.has(person.tool_instance_id):
		var previous: ItemInstance = items[person.tool_instance_id]
		if previous.custodian_person_id == person_id:
			previous.custodian_person_id = -1
			previous.equipped_slot = &""
	person.tool_instance_id = instance_id
	inst.custodian_person_id = person_id
	inst.equipped_slot = &"TOOL"
	state_changed.emit()
	return true


func household_buy_item(household_id: int, definition_id: StringName) -> int:
	## Purchase requires household money and real market stock; money transfers to the trader.
	if not households.has(household_id) or not item_definitions.has(definition_id):
		return -1
	var def: ItemDefinition = item_definitions[definition_id]
	var account := _account(household_id)
	if def.base_price <= 0 or treasury.balance(account) < def.base_price:
		return -1
	if not market.take_item(String(definition_id)):
		return -1
	if not treasury.transfer(account, "trader", def.base_price, "market_purchase"):
		market.return_item(String(definition_id))
		return -1
	return _new_item(definition_id, household_id, def.durability_max)


func repair_tool(household: HouseholdData, inst: ItemInstance, summary) -> bool:
	## Repair consumes materials and restores condition; it never creates a second item.
	if household == null or inst == null:
		return false
	var def: ItemDefinition = item_definitions.get(inst.definition_id)
	if def == null or def.category != &"tool" or inst.condition >= 1.0:
		return false
	if float(household.stock.get("wood", 0.0)) < TOOL_REPAIR_WOOD:
		return false
	household.stock["wood"] = float(household.stock["wood"]) - TOOL_REPAIR_WOOD
	inst.condition = 1.0
	if summary != null:
		summary["repairs"] = int(summary.get("repairs", 0)) + 1
	return true


func challenge_food_relief(amount_each: float, reason: String = "challenge_food_purchase") -> int:
	## External purchase: the treasury pays the trader so every household receives food
	## (recorded ledger transfer; no goods are created without a transaction).
	if amount_each <= 0.0 or treasury == null:
		return 0
	var price := roundi(amount_each * float(Market.PRICES["food"]))
	var spent := 0
	for household in households.values():
		if treasury.transfer("treasury", "trader", price, reason):
			household.stock["food"] = float(household.stock.get("food", 0.0)) + amount_each
			spent += price
	state_changed.emit()
	return spent


func challenge_wood_relief(amount_each: float, reason: String = "challenge_wood_purchase") -> int:
	## External purchase of firewood for every household, paid by the treasury to the trader.
	if amount_each <= 0.0 or treasury == null:
		return 0
	var price := roundi(amount_each * float(Market.PRICES["wood"]))
	var spent := 0
	for household in households.values():
		if treasury.transfer("treasury", "trader", price, reason):
			household.stock["wood"] = float(household.stock.get("wood", 0.0)) + amount_each
			spent += price
	state_changed.emit()
	return spent


func transfer_goods(from_household_id: int, to_household_id: int, good: String, amount: float) -> bool:
	## Move goods between household stores: source decreases and destination increases by the same amount.
	if from_household_id == to_household_id or amount <= 0.0:
		return false
	if not households.has(from_household_id) or not households.has(to_household_id):
		return false
	var source: HouseholdData = households[from_household_id]
	var target: HouseholdData = households[to_household_id]
	if float(source.stock.get(good, 0.0)) < amount - 0.0001:
		return false
	source.stock[good] = float(source.stock.get(good, 0.0)) - amount
	target.stock[good] = float(target.stock.get(good, 0.0)) + amount
	state_changed.emit()
	return true


func _wear_items(_summary: Dictionary) -> void:
	for inst in items.values():
		var def: ItemDefinition = item_definitions.get(inst.definition_id)
		if def == null or inst.condition <= 0.0:
			continue
		var in_use := false
		if def.category == &"clothing" and inst.custodian_person_id >= 0:
			in_use = true
		elif def.category == &"tool" and inst.custodian_person_id >= 0:
			var holder: PersonData = persons.get(inst.custodian_person_id)
			if holder != null and holder.alive and holder.job_id != &"" and jobs.has(holder.job_id):
				var job: JobDefinition = jobs[holder.job_id]
				if job.required_tool == inst.definition_id:
					in_use = true
		if in_use:
			# Snap to 4 decimals so wear is deterministic across JSON save/load round-trips.
			inst.condition = snappedf(maxf(0.0, inst.condition - def.wear_per_season), 0.0001)


func _household_purchases(season_name: String, summary: Dictionary) -> void:
	for household in households.values():
		var members := living_members(household)
		if members.is_empty():
			continue
		# Priority 2: personal necessities - basic clothing and footwear for every member.
		for member in members:
			if not has_usable_clothing(member, &"BODY_CLOTHING"):
				var tunic_id := household_buy_item(household.id, &"clothing_tunic")
				if tunic_id >= 0:
					equip_clothing(member.id, tunic_id)
					summary["bought"] = int(summary.get("bought", 0)) + 1
			if not has_usable_clothing(member, &"FOOTWEAR"):
				var shoes_id := household_buy_item(household.id, &"clothing_shoes")
				if shoes_id >= 0:
					equip_clothing(member.id, shoes_id)
					summary["bought"] = int(summary.get("bought", 0)) + 1
			if season_name == "AUTUMN" or season_name == "WINTER":
				if not has_usable_clothing(member, &"OUTER_CLOTHING"):
					var cloak_id := household_buy_item(household.id, &"clothing_cloak")
					if cloak_id >= 0:
						equip_clothing(member.id, cloak_id)
						summary["bought"] = int(summary.get("bought", 0)) + 1
		# Priority 3: housing and maintenance - repair a worn house with wood and coins.
		if household.house_condition < HOUSE_REPAIR_THRESHOLD and repair_house(household):
			summary["house_repairs"] = int(summary.get("house_repairs", 0)) + 1
		# Priority 4: work continuity - required tools, then repairs.
		for member in members:
			if member.job_id == &"" or not jobs.has(member.job_id):
				continue
			var job: JobDefinition = jobs[member.job_id]
			if job.required_tool == &"" or tool_efficiency(member, job) >= 1.0:
				continue
			var repaired := false
			for inst in items.values().duplicate():
				if inst.owner_id == household.id and inst.definition_id == job.required_tool and inst.custodian_person_id < 0 and inst.condition > 0.0:
					if repair_tool(household, inst, summary) and assign_tool(member.id, inst.instance_id):
						repaired = true
						break
			if repaired:
				continue
			var tool_id := household_buy_item(household.id, job.required_tool)
			if tool_id >= 0:
				assign_tool(member.id, tool_id)
				summary["bought"] = int(summary.get("bought", 0)) + 1
		for inst in items.values().duplicate():
			if inst.owner_id != household.id or inst.custodian_person_id < 0:
				continue
			var def: ItemDefinition = item_definitions.get(inst.definition_id)
			if def != null and def.category == &"tool" and inst.condition <= TOOL_REPAIR_THRESHOLD:
				repair_tool(household, inst, summary)
		# Priority 5: comfort - one of each basic household good when affordable
		# and the household still keeps a survival buffer (lower priority never drains food money).
		var buffer := roundi(food_need_of(household) * COMFORT_SAVINGS_BUFFER_SEASONS * float(Market.PRICES["food"]))
		for def_id in COMFORT_FIXTURES:
			if household_has_item(household.id, def_id):
				continue
			var price: int = int(item_definitions[def_id].base_price)
			if treasury.balance(_account(household.id)) - price < buffer:
				continue
			var item_id := household_buy_item(household.id, def_id)
			if item_id >= 0:
				summary["bought"] = int(summary.get("bought", 0)) + 1


func compute_living_standard(household: HouseholdData, _season_name: String = "") -> int:
	## Living standard tiers 1..5 from sustained conditions, not cash alone (Closed Living Economy §12).
	var members := living_members(household)
	if members.is_empty():
		return 1
	var food_ok := float(household.stock.get("food", 0.0)) >= reserve_food(household) - 0.001
	var fuel_ok := float(household.stock.get("wood", 0.0)) >= reserve_wood() - 0.001
	var clothing_ok := true
	var winter_ok := true
	var tools_ok := true
	for member in members:
		if not has_usable_clothing(member, &"BODY_CLOTHING") or not has_usable_clothing(member, &"FOOTWEAR"):
			clothing_ok = false
		if not has_usable_clothing(member, &"OUTER_CLOTHING"):
			winter_ok = false
		if member.job_id != &"" and jobs.has(member.job_id):
			var job: JobDefinition = jobs[member.job_id]
			if job.required_tool != &"" and not has_usable_tool(member, job.required_tool):
				tools_ok = false
	var fixture_count := 0
	for def_id in COMFORT_FIXTURES:
		if household_has_item(household.id, def_id):
			fixture_count += 1
	var coins := treasury.balance(_account(household.id))
	var housing := housing_score(household)
	var tier := 1
	if food_ok and fuel_ok and clothing_ok:
		tier = 2
	if tier >= 2 and tools_ok and fixture_count >= 2 and coins >= 1000 \
			and housing >= float(HOUSING_TIER_MINIMUMS[3]):
		tier = 3
	if tier >= 3 and fixture_count >= 4 and winter_ok and coins >= 5000 \
			and housing >= float(HOUSING_TIER_MINIMUMS[4]):
		tier = 4
	if tier >= 4 and coins >= 20000 and household.house_level >= 2 \
			and housing >= float(HOUSING_TIER_MINIMUMS[5]):
		tier = 5
	return tier


func housing_score(household: HouseholdData) -> float:
	## Housing quality 0..100, separate from cash (Closed Living Economy §9.3, §12.2):
	## structural condition 40, space/crowding 20, house level 20, furniture 15, storage 5.
	## A wealthy family in a damaged, overcrowded house therefore gets a low housing score.
	var members := living_members(household).size()
	if members <= 0:
		return 0.0
	var capacity := maxi(household.capacity(), 1)
	var condition_part := 40.0 * clampf(household.house_condition, 0.0, 1.0)
	var over := maxf(0.0, float(members - capacity))
	var space_part := 20.0 * clampf(1.0 - over * 0.5, 0.0, 1.0)
	var level_part := 20.0 * clampf(float(household.house_level - 1) / 2.0, 0.0, 1.0)
	var fixture_count := 0
	for def_id in COMFORT_FIXTURES:
		if household_has_item(household.id, def_id):
			fixture_count += 1
	var fixture_part := 15.0 * clampf(float(fixture_count) / float(COMFORT_FIXTURES.size()), 0.0, 1.0)
	var storage_part := 5.0 if household_has_item(household.id, &"furniture_chest") else 0.0
	return condition_part + space_part + level_part + fixture_part + storage_part


func _decay_house_conditions(season_name: String, summary: Dictionary) -> void:
	## Every house wears each season (faster in winter and when overcrowded).
	var multiplier := HOUSE_CONDITION_WINTER_MULTIPLIER if season_name == "WINTER" else 1.0
	for household in households.values():
		var loss := HOUSE_CONDITION_DECAY * multiplier
		if household.member_ids.size() > household.capacity():
			loss += HOUSE_CONDITION_CROWDED_DECAY
		var before: float = household.house_condition
		household.house_condition = clampf(before - loss, 0.0, 1.0)
		summary["house_condition_loss"] = float(summary.get("house_condition_loss", 0.0)) + (before - household.house_condition)


func repair_house(household: HouseholdData) -> bool:
	## Housing maintenance (Closed Living Economy §4.2 priority 3, §9.3): wood and coins from
	## the household restore house condition. Refused at full condition or without materials/coins.
	if household == null or not households.has(household.id):
		return false
	if household.house_condition >= 1.0 - 0.0001:
		return false
	if float(household.stock.get("wood", 0.0)) < HOUSE_REPAIR_WOOD - 0.0001:
		return false
	if treasury.balance(_account(household.id)) < HOUSE_REPAIR_COST:
		return false
	if not treasury.transfer(_account(household.id), "treasury", HOUSE_REPAIR_COST, "house_repair"):
		return false
	household.stock["wood"] = float(household.stock.get("wood", 0.0)) - HOUSE_REPAIR_WOOD
	var before: float = household.house_condition
	household.house_condition = minf(1.0, before + HOUSE_REPAIR_GAIN)
	house_repair_records.append({
		"season": treasury.season_label, "household_id": household.id,
		"gain": household.house_condition - before, "cost": HOUSE_REPAIR_COST, "wood": HOUSE_REPAIR_WOOD,
	})
	if house_repair_records.size() > 200:
		house_repair_records = house_repair_records.slice(house_repair_records.size() - 200)
	return true


func _update_living_standard(season_name: String) -> void:
	for household in households.values():
		household.living_standard = compute_living_standard(household, season_name)


func _update_personal_needs(season_name: String, ration_shares: Dictionary,
		fuel_ok: Dictionary, _summary: Dictionary) -> void:
	## Seasonal needs update (Closed Living Economy §5.3-5.4): uses the ration share the
	## household actually received, its fuel, clothing and house condition, so a day that
	## ran visibly and an off-screen settlement produce identical values.
	for household in households.values():
		var share := float(ration_shares.get(household.id, 1.0))
		var fuel_met: bool = bool(fuel_ok.get(household.id, true))
		for member in living_members(household):
			_apply_person_needs(member, household, season_name, share, fuel_met)


func _apply_person_needs(person: PersonData, household: HouseholdData, season_name: String,
		food_share: float, fuel_ok: bool) -> void:
	# Hunger: 0 fed .. 100 starving; a short ration moves it toward the missing share.
	var hunger_target := (1.0 - clampf(food_share, 0.0, 1.0)) * 100.0
	person.hunger = clampf(lerpf(person.hunger, hunger_target, NEED_ADJUST_RATE), 0.0, 100.0)
	# Warmth: fuel in cold seasons, cloak and body clothing, shelter quality.
	var warmth_target := 100.0
	if not fuel_ok:
		warmth_target -= WINTER_NO_FUEL_WARMTH_LOSS if season_name == "WINTER" else COLD_SEASON_NO_FUEL_WARMTH_LOSS
	if season_name in COLD_SEASONS and not has_usable_clothing(person, &"OUTER_CLOTHING"):
		warmth_target -= NO_CLOAK_WARMTH_LOSS
	if not has_usable_clothing(person, &"BODY_CLOTHING"):
		warmth_target -= NO_BODY_CLOTHING_WARMTH_LOSS
	warmth_target -= (1.0 - clampf(household.house_condition, 0.0, 1.0)) * HOUSE_CONDITION_WARMTH_LOSS
	person.warmth = clampf(lerpf(person.warmth, clampf(warmth_target, 0.0, 100.0), NEED_ADJUST_RATE), 0.0, 100.0)
	# Fatigue: work, hunger and cold tire; sleep between seasons restores toward the target.
	var fatigue_target := IDLE_FATIGUE_TARGET
	if person.age >= MIN_WORK_AGE and person.job_id != &"" and jobs.has(person.job_id):
		fatigue_target = WORKER_FATIGUE_TARGET
	if food_share < 0.999:
		fatigue_target += HUNGRY_FATIGUE_BONUS
	if season_name == "WINTER" and not fuel_ok:
		fatigue_target += COLD_FATIGUE_BONUS
	if person.age >= ELDER_AGE:
		fatigue_target += ELDER_FATIGUE_BONUS
	person.fatigue = clampf(lerpf(person.fatigue, fatigue_target, NEED_ADJUST_RATE), 0.0, 100.0)
	# Health: chronic hunger, cold and exhaustion hurt; adequate conditions and a healer restore.
	var health_delta := 0.0
	if person.hunger > 50.0:
		health_delta -= (person.hunger - 50.0) * 0.10
	if person.warmth < 30.0:
		health_delta -= (30.0 - person.warmth) * 0.10
	if person.fatigue > 70.0:
		health_delta -= (person.fatigue - 70.0) * 0.05
	if person.hunger < 25.0 and person.warmth > 60.0 and person.fatigue < 50.0:
		health_delta += HEALTH_RECOVERY_BASE + (HEALTH_RECOVERY_HEALER_BONUS if has_healer else 0.0)
	person.health = clampf(person.health + health_delta, 0.0, 100.0)
	# Social contact: family at home and the church raise it; living alone lowers it.
	var social_target := SOCIAL_TARGET_BASE
	if household.member_ids.size() >= 2:
		social_target += SOCIAL_TARGET_PARTNER_HOME
	if household.member_ids.size() == 1:
		social_target += SOCIAL_TARGET_ALONE
	if has_church:
		social_target += SOCIAL_TARGET_CHURCH
	if person.age < ADULT_AGE:
		social_target += SOCIAL_TARGET_CHILD
	person.social_need = clampf(lerpf(person.social_need, clampf(social_target, 0.0, 100.0), SOCIAL_ADJUST_RATE), 0.0, 100.0)
	refresh_personal_satisfaction(person)


func _refresh_all_personal_satisfaction() -> void:
	## After settlement purchases: people who just received clothing feel the difference.
	for person in persons.values():
		if person.alive and not person.departed:
			refresh_personal_satisfaction(person)


func refresh_personal_satisfaction(person: PersonData) -> void:
	## Personal satisfaction from the person's current needs and clothing (Closed Living Economy §13.1).
	var clothing_ok := has_usable_clothing(person, &"BODY_CLOTHING") and has_usable_clothing(person, &"FOOTWEAR")
	person.personal_satisfaction = PersonNeeds.satisfaction(person, clothing_ok)


func village_quality_of_life() -> Dictionary:
	## Village-level quality-of-life indicators (Closed Living Economy §13.6, S8 Phase F):
	## averages over living people and households; never money.
	var people: Array[PersonData] = []
	for person in persons.values():
		if person.alive and not person.departed:
			people.append(person)
	var count := people.size()
	var totals: Dictionary = {"hunger": 0.0, "fatigue": 0.0, "warmth": 0.0, "health": 0.0,
		"social_need": 0.0, "personal_satisfaction": 0.0}
	for person in people:
		totals["hunger"] += person.hunger
		totals["fatigue"] += person.fatigue
		totals["warmth"] += person.warmth
		totals["health"] += person.health
		totals["social_need"] += person.social_need
		totals["personal_satisfaction"] += person.personal_satisfaction
	for key in totals.keys():
		totals[key] = float(totals[key]) / float(count) if count > 0 else 0.0
	var household_count := households.size()
	var hcount := float(maxi(household_count, 1))
	var satisfaction_total := 0.0
	var condition_total := 0.0
	var housing_total := 0.0
	var tier_total := 0.0
	for household in households.values():
		satisfaction_total += household.satisfaction
		condition_total += household.house_condition
		housing_total += housing_score(household)
		tier_total += float(household.living_standard)
	totals["household_satisfaction"] = satisfaction_total / hcount if household_count > 0 else 0.0
	totals["house_condition"] = condition_total / hcount if household_count > 0 else 0.0
	totals["housing_score"] = housing_total / hcount if household_count > 0 else 0.0
	totals["living_standard"] = tier_total / hcount if household_count > 0 else 0.0
	totals["population"] = count
	totals["households"] = household_count
	return totals


func begin_season(season_name: String, year: int) -> bool:
	## Start of the representative day (Design Decisions §1, Closed Living Economy §6.3/§6.4):
	## the season's food ration leaves household stock once and is allocated to each person.
	## Workers carry the midday share as packed food; meals eat the ration during the day and
	## the season settlement only finishes what was not eaten, so it is never charged twice.
	var label := "%d %s" % [year, season_name]
	if day_label == label:
		return false
	day_label = label
	current_season = season_name
	day_food.clear()
	current_phase = ""
	_schedule_key = ""
	for household in households.values():
		var need := food_need_of(household)
		var stock := float(household.stock.get("food", 0.0))
		var taken := minf(stock, need)
		household.stock["food"] = stock - taken
		day_food[household.id] = {"need": need, "taken": taken}
		var share := 1.0 if need <= 0.0001 else taken / need
		for member_id in household.member_ids:
			var person: PersonData = persons.get(member_id)
			if person == null or not person.alive:
				continue
			var ration := (FOOD_PER_ADULT if person.is_adult() else FOOD_PER_CHILD) * share
			person.daily_ration = ration
			person.meals_eaten = 0.0
			person.packed_food = ration * PACKED_MEAL_SHARE if _works_away(person) else 0.0
	state_changed.emit()
	return true


func _works_away(person: PersonData) -> bool:
	## Workers (including 14-17 apprentices) eat their midday meal away from home.
	return person.age >= MIN_WORK_AGE and person.job_id != &"" and jobs.has(person.job_id)


func _serve_meal(phase_name: String) -> void:
	## Eats the meal of a daily phase from each person's allocated ration. The midday meal of
	## workers comes out of their packed food; household stock is not touched here.
	if not MEAL_SHARES.has(phase_name):
		return
	var share := float(MEAL_SHARES[phase_name])
	for person in persons.values():
		if not person.alive or person.departed or float(person.daily_ration) <= 0.0:
			continue
		var ration: float = float(person.daily_ration)
		var left: float = ration - float(person.meals_eaten)
		if left <= 0.0001:
			continue
		var amount: float = minf(ration * share, left)
		if phase_name == "MIDDAY_MEAL" and float(person.packed_food) > 0.0:
			person.packed_food = maxf(0.0, float(person.packed_food) - minf(amount, float(person.packed_food)))
		person.meals_eaten = float(person.meals_eaten) + amount


func _finish_day(household: HouseholdData, summary: Dictionary) -> float:
	## End of the representative day: eat whatever the meals left over and return the
	## household's food shortfall (need minus what the day's ration could take) for satisfaction.
	for member_id in household.member_ids:
		var person: PersonData = persons.get(member_id)
		if person == null or not person.alive:
			continue
		person.meals_eaten = person.daily_ration
		person.daily_ration = 0.0
		person.packed_food = 0.0
	var info: Dictionary = day_food.get(household.id, {})
	var need := float(info.get("need", 0.0))
	var taken := float(info.get("taken", 0.0))
	summary["food_eaten"] = float(summary["food_eaten"]) + taken
	return maxf(0.0, need - taken)


func food_storage_capacity(household: HouseholdData) -> float:
	## Food kept above this spoils at season end: base + bigger houses + a storage chest.
	var capacity := FOOD_STORAGE_BASE + FOOD_STORAGE_PER_HOUSE_LEVEL * float(maxi(household.house_level - 1, 0))
	if household_has_item(household.id, &"furniture_chest"):
		capacity += FOOD_STORAGE_CHEST_BONUS
	return capacity


func _apply_spoilage(season_name: String, year: int, summary: Dictionary) -> void:
	## Stored food above the household storage spoils by FOOD_SPOILAGE_RATE, removed through a
	## recorded loss (Closed Living Economy §6.6, §23.5 scenario 9).
	for household in households.values():
		var food := float(household.stock.get("food", 0.0))
		var excess := food - food_storage_capacity(household)
		if excess <= 0.0001:
			continue
		var spoiled := excess * FOOD_SPOILAGE_RATE
		if spoiled <= 0.0001:
			continue
		household.stock["food"] = food - spoiled
		summary["food_spoiled"] = float(summary["food_spoiled"]) + spoiled
		spoilage_records.append({
			"season": "%d %s" % [year, season_name], "household_id": household.id,
			"good": "food", "amount": spoiled,
		})
	if spoilage_records.size() > 200:
		spoilage_records = spoilage_records.slice(spoilage_records.size() - 200)


func set_schedule_time(season_seconds: float) -> void:
	## Representative day clock: updates each person's activity and serves the day's meals
	## (breakfast, packed midday meal, evening meal at home) from the ration allocated by
	## begin_season. Household stock and money are never touched here. Evening sub-slices
	## add household tasks, shopping (one idle adult per household), worship (devout
	## non-workers when the church is open) and socialising (S8 Phase G).
	var phase := DailySchedule.phase_at(season_seconds)
	var phase_name := str(phase["name"])
	var key := DailySchedule.activity_key(season_seconds)
	if key == _schedule_key and phase_name == current_phase:
		return
	_schedule_key = key
	var phase_changed := phase_name != current_phase
	current_phase = phase_name
	var shoppers := _shopper_ids()
	for person in persons.values():
		if person.alive and not person.departed:
			person.current_activity = DailySchedule.activity_for(
				person, season_seconds, shoppers.has(person.id), has_church)
	if phase_changed:
		_serve_meal(phase_name)
	state_changed.emit()


func _shopper_ids() -> Dictionary:
	## One shopper per household: the lowest-id living adult without a job (workers rest).
	var result: Dictionary = {}
	var household_ids: Array = households.keys()
	household_ids.sort()
	for household_id in household_ids:
		var household: HouseholdData = households[household_id]
		var chosen := -1
		for member_id in household.member_ids:
			var person: PersonData = persons.get(member_id)
			if person == null or not person.alive or person.departed or not person.is_adult():
				continue
			if person.job_id != &"":
				continue
			if chosen < 0 or person.id < chosen:
				chosen = person.id
		if chosen >= 0:
			result[chosen] = true
	return result


# ------------------------------------------------------------------ save / load

func _float_map_to_strings(source: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key in source:
		result[str(key)] = float(source[key])
	return result


func _int_map_to_strings(source: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key in source:
		result[str(key)] = int(source[key])
	return result


func to_dict() -> Dictionary:
	var person_list: Array = []
	for person in persons.values():
		var former: Array = []
		for old_job in person.former_jobs:
			former.append(String(old_job))
		person_list.append({
			"id": person.id,
			"name": person.name,
			"sex": int(person.sex),
			"age": person.age,
			"attributes": person.attributes.duplicate(true),
			"skills": person.skills.duplicate(true),
			"job_id": String(person.job_id),
			"former_jobs": former,
			"pregnant": person.pregnant,
			"household_id": person.household_id,
			"family_id": person.family_id,
			"father_id": person.father_id,
			"mother_id": person.mother_id,
			"partner_id": person.partner_id,
			"alive": person.alive,
			"departed": person.departed,
			"current_activity": String(person.current_activity),
			"activity_reason": person.activity_reason,
			"activity_layer": String(person.activity_layer),
			"mode": String(person.mode),
			"previous_mode": String(person.previous_mode),
			"command": person.command.duplicate(true),
			"chain_clip": String(person.chain_clip),
			"chain_job": String(person.chain_job),
			"chain_step": person.chain_step,
			"chain_blocked_step": person.chain_blocked_step,
			"chain_blocked": person.chain_blocked,
			"energy": person.energy,
			"spirit": person.spirit,
			"lost_work_seconds": person.lost_work_seconds,
			"free_choice": String(person.free_choice),
			"ambition": String(person.ambition),
			"ambition_job": String(person.ambition_job),
			"ambition_done": person.ambition_done,
			"titles": person.titles.duplicate(),
			"chronicle": person.chronicle.duplicate(true),
			"chronicle_older": person.chronicle_older,
			"clothing_slots": person.clothing_slots.duplicate(),
			"tool_instance_id": person.tool_instance_id,
			"packed_food": person.packed_food,
			"daily_ration": person.daily_ration,
			"meals_eaten": person.meals_eaten,
			"hunger": person.hunger,
			"fatigue": person.fatigue,
			"warmth": person.warmth,
			"health": person.health,
			"social_need": person.social_need,
			"personal_satisfaction": person.personal_satisfaction,
			"combat_skills": _float_map_to_strings(person.combat_skills),
			"combat_skill_idle": _int_map_to_strings(person.combat_skill_idle),
			"combat_skill_peaks": _float_map_to_strings(person.combat_skill_peaks),
			"wounded": person.wounded,
			"scars": person.scars,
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
			"living_standard": household.living_standard,
			"house_condition": household.house_condition,
		})
	var item_list: Array = []
	for inst in items.values():
		item_list.append({
			"instance_id": inst.instance_id,
			"definition_id": String(inst.definition_id),
			"owner_type": inst.owner_type,
			"owner_id": inst.owner_id,
			"custodian_person_id": inst.custodian_person_id,
			"condition": inst.condition,
			"durability": inst.durability,
			"quality": inst.quality,
			"equipped_slot": String(inst.equipped_slot),
		})
	var loan_list: Dictionary = {}
	for household_id in loans:
		loan_list[household_id] = loans[household_id].duplicate()
	return {
		"persons": person_list,
		"households": household_list,
		"families": families.duplicate(true),
		"loans": loan_list,
		"items": item_list,
		"next_item_id": next_item_id,
		"current_phase": current_phase,
		"current_season": current_season,
		"village_chronicle": village_chronicle.duplicate(true),
		"day_label": day_label,
		"day_food": day_food.duplicate(true),
		"spoilage_records": spoilage_records.duplicate(true),
		"house_repair_records": house_repair_records.duplicate(true),
		"government_purchase_records": government_purchase_records.duplicate(true),
		"vacant_houses": vacant_houses.duplicate(),
		"closed_household_ids": closed_household_ids.duplicate(),
		"next_person_id": next_person_id,
		"next_household_id": next_household_id,
		"next_family_id": next_family_id,
		"newcomer_counter": newcomer_counter,
		"last_year": _last_year,
		"treasury_accounts": treasury.accounts.duplicate(),
		"trader_bought": market.trader_bought.duplicate(),
		"market_item_stock": market.item_stock.duplicate(),
		"rng_state": str(rng.state),
		"flags": {"has_church": has_church, "has_school": has_school, "has_healer": has_healer},
	}


func from_dict(data: Dictionary) -> void:
	persons.clear()
	households.clear()
	families.clear()
	loans.clear()
	items.clear()
	vacant_houses.clear()
	closed_household_ids.clear()
	_load_jobs()
	_load_items()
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
		var old_jobs: Array[StringName] = []
		for old_job in raw.get("former_jobs", []):
			old_jobs.append(StringName(str(old_job)))
		person.former_jobs = old_jobs
		person.pregnant = bool(raw.get("pregnant", false))
		person.household_id = int(raw.get("household_id", -1))
		person.family_id = int(raw.get("family_id", -1))
		person.father_id = int(raw.get("father_id", -1))
		person.mother_id = int(raw.get("mother_id", -1))
		person.partner_id = int(raw.get("partner_id", -1))
		person.alive = bool(raw.get("alive", true))
		person.departed = bool(raw.get("departed", false))
		person.current_activity = StringName(str(raw.get("current_activity", "IDLE")))
		person.activity_reason = str(raw.get("activity_reason", ""))
		person.activity_layer = StringName(str(raw.get("activity_layer", "SCHEDULE")))
		person.mode = StringName(str(raw.get("mode", "ASSIGNED")))
		person.previous_mode = StringName(str(raw.get("previous_mode", "ASSIGNED")))
		var command_map: Dictionary = {}
		for key in raw.get("command", {}):
			command_map[str(key)] = raw["command"][key]
		person.command = command_map
		person.chain_clip = StringName(str(raw.get("chain_clip", "")))
		person.chain_job = StringName(str(raw.get("chain_job", "")))
		person.chain_step = int(raw.get("chain_step", -1))
		person.chain_blocked_step = int(raw.get("chain_blocked_step", -1))
		person.chain_blocked = str(raw.get("chain_blocked", ""))
		person.energy = float(raw.get("energy", 100.0))
		person.spirit = float(raw.get("spirit", 70.0))
		person.lost_work_seconds = float(raw.get("lost_work_seconds", 0.0))
		person.free_choice = StringName(str(raw.get("free_choice", "")))
		person.ambition = StringName(str(raw.get("ambition", "")))
		person.ambition_job = StringName(str(raw.get("ambition_job", "")))
		person.ambition_done = bool(raw.get("ambition_done", false))
		var title_list: Array[String] = []
		for title in raw.get("titles", []):
			title_list.append(str(title))
		person.titles = title_list
		var chronicle_list: Array[Dictionary] = []
		for entry in raw.get("chronicle", []):
			if entry is Dictionary:
				chronicle_list.append((entry as Dictionary).duplicate(true))
		person.chronicle = chronicle_list
		person.chronicle_older = int(raw.get("chronicle_older", 0))
		var slots: Dictionary = {}
		for slot_key in raw.get("clothing_slots", {}):
			slots[str(slot_key)] = int(raw["clothing_slots"][slot_key])
		person.clothing_slots = slots
		person.tool_instance_id = int(raw.get("tool_instance_id", -1))
		person.packed_food = float(raw.get("packed_food", 0.0))
		person.daily_ration = float(raw.get("daily_ration", 0.0))
		person.meals_eaten = float(raw.get("meals_eaten", 0.0))
		person.hunger = float(raw.get("hunger", 0.0))
		person.fatigue = float(raw.get("fatigue", 0.0))
		person.warmth = float(raw.get("warmth", 100.0))
		person.health = float(raw.get("health", 100.0))
		person.social_need = float(raw.get("social_need", 70.0))
		person.personal_satisfaction = float(raw.get("personal_satisfaction", 70.0))
		person.wounded = bool(raw.get("wounded", false))
		person.scars = int(raw.get("scars", 0))
		var combat_map: Dictionary = {}
		for key in raw.get("combat_skills", {}):
			combat_map[StringName(str(key))] = float(raw["combat_skills"][key])
		person.combat_skills = combat_map
		var idle_map: Dictionary = {}
		for key in raw.get("combat_skill_idle", {}):
			idle_map[StringName(str(key))] = int(raw["combat_skill_idle"][key])
		person.combat_skill_idle = idle_map
		var peak_map: Dictionary = {}
		for key in raw.get("combat_skill_peaks", {}):
			peak_map[StringName(str(key))] = float(raw["combat_skill_peaks"][key])
		person.combat_skill_peaks = peak_map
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
		household.living_standard = int(raw.get("living_standard", 1))
		household.house_condition = float(raw.get("house_condition", 1.0))
		households[household.id] = household
	for raw in data.get("items", []):
		var inst := ItemInstance.new()
		inst.instance_id = int(raw["instance_id"])
		inst.definition_id = StringName(str(raw.get("definition_id", "")))
		inst.owner_type = str(raw.get("owner_type", "household"))
		inst.owner_id = int(raw.get("owner_id", -1))
		inst.custodian_person_id = int(raw.get("custodian_person_id", -1))
		inst.condition = float(raw.get("condition", 1.0))
		inst.durability = float(raw.get("durability", 1.0))
		inst.quality = float(raw.get("quality", 1.0))
		inst.equipped_slot = StringName(str(raw.get("equipped_slot", "")))
		items[inst.instance_id] = inst
	next_item_id = int(data.get("next_item_id", 1))
	current_phase = str(data.get("current_phase", ""))
	current_season = str(data.get("current_season", "SPRING"))
	village_chronicle.clear()
	for entry in data.get("village_chronicle", []):
		if entry is Dictionary:
			village_chronicle.append((entry as Dictionary).duplicate(true))
	_schedule_key = ""
	day_label = str(data.get("day_label", ""))
	day_food.clear()
	for key in data.get("day_food", {}):
		var day_raw: Dictionary = data["day_food"][key]
		day_food[int(key)] = {"need": float(day_raw.get("need", 0.0)), "taken": float(day_raw.get("taken", 0.0))}
	spoilage_records.clear()
	for raw_record in data.get("spoilage_records", []):
		spoilage_records.append({
			"season": str(raw_record.get("season", "")),
			"household_id": int(raw_record.get("household_id", 0)),
			"good": str(raw_record.get("good", "food")),
			"amount": float(raw_record.get("amount", 0.0)),
		})
	house_repair_records.clear()
	for raw_record in data.get("house_repair_records", []):
		house_repair_records.append({
			"season": str(raw_record.get("season", "")),
			"household_id": int(raw_record.get("household_id", 0)),
			"gain": float(raw_record.get("gain", 0.0)),
			"cost": int(raw_record.get("cost", 0)),
			"wood": float(raw_record.get("wood", 0.0)),
		})
	government_purchase_records.clear()
	for raw_record in data.get("government_purchase_records", []):
		var record: Dictionary = (raw_record as Dictionary).duplicate(true)
		government_purchase_records.append(record)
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
	for item_key in data.get("market_item_stock", {}):
		market.item_stock[str(item_key)] = int(data["market_item_stock"][item_key])
	var flags: Dictionary = data.get("flags", {})
	has_church = bool(flags.get("has_church", false))
	has_school = bool(flags.get("has_school", false))
	has_healer = bool(flags.get("has_healer", false))
	var saved_state := int(str(data.get("rng_state", "0")))
	if saved_state != 0:
		rng.state = saved_state
	state_changed.emit()
