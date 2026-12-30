extends SceneTree
## S8 part 2 checks: house condition decay and household maintenance, housing score and its
## role in living-standard tiers, personal needs (hunger, fatigue, warmth, health, social,
## personal satisfaction), village quality-of-life indicators, unmet-need work penalties,
## full daily routines (evening meal, chores, shopping, worship, socialising), save/load of
## the new state and visible/off-screen equivalence with needs active.
## Run: godot --headless --path . --script res://tests/test_needs_housing.gd

const SEASONS: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const TABLE_PLAN: Array[StringName] = [
	&"woodcutter", &"farmer", &"quarryman", &"farmer",
	&"builder", &"farmer", &"guard", &"farmer",
]

var checks: int = 0
var failures: int = 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label)


func approx(value: float, expected: float, tolerance: float = 0.001) -> bool:
	return absf(value - expected) <= tolerance


func make_society(seed_value: int, with_stock: bool) -> PopulationManager:
	var society := PopulationManager.new()
	society.setup(seed_value, with_stock)
	return society


func set_average(person: PersonData) -> void:
	person.age = 25
	person.attributes = {
		"strength": 50, "speed": 50, "technical": 50, "intellect": 50, "resilience": 50,
		"literacy": 0, "knowledge": 50, "religiousness": 50,
	}
	person.skills = {}
	person.pregnant = false


func set_all_average(society: PopulationManager) -> void:
	for person in society.persons.values():
		if person.alive:
			set_average(person)


func set_stock(society: PopulationManager, food: float, wood: float) -> void:
	for household in society.households.values():
		household.stock = {"food": food, "wood": wood, "stone": 0.0}


func assign_jobs(society: PopulationManager) -> void:
	for index in TABLE_PLAN.size():
		society.assign_job(index + 1, TABLE_PLAN[index])


func dress(society: PopulationManager, household_id: int, with_cloak: bool = true) -> void:
	## Gives every member a tunic and shoes (and optionally a winter cloak).
	var household: HouseholdData = society.households[household_id]
	for member_id in household.member_ids:
		var person: PersonData = society.persons.get(member_id)
		if person == null:
			continue
		society.equip_clothing(member_id, society.grant_item(household_id, &"clothing_tunic"))
		society.equip_clothing(member_id, society.grant_item(household_id, &"clothing_shoes"))
		if with_cloak:
			society.equip_clothing(member_id, society.grant_item(household_id, &"clothing_cloak"))


func add_extra_members(society: PopulationManager, household_id: int, count: int) -> void:
	## Adds dummy residents to crowd a house (no jobs, no attributes needed).
	var household: HouseholdData = society.households[household_id]
	for i in count:
		var extra := PersonData.new()
		extra.id = 900 + i
		extra.name = "Guest %d" % i
		extra.age = 25
		extra.household_id = household_id
		extra.alive = true
		society.persons[extra.id] = extra
		household.member_ids.append(extra.id)


# ------------------------------------------------------------------ 1. house condition decay and repair

func test_house_condition_decay_and_repair() -> void:
	var society := make_society(21, true)
	set_all_average(society)
	set_stock(society, 100.0, 20.0)
	var house: HouseholdData = society.households[1]
	check(approx(house.house_condition, 1.0), "a new house starts at condition 1.0")
	var summary := society.process_season("SPRING", 1)
	check(approx(house.house_condition, 0.98),
		"spring wears the house by 0.02 (%.3f)" % house.house_condition)
	check(approx(float(summary["house_condition_loss"]), 4.0 * 0.02),
		"summary records the condition loss across four houses (%.3f)" % float(summary["house_condition_loss"]))
	check(int(summary["house_repairs"]) == 0, "a sound house needs no repair")
	# Winter wears houses 1.5x faster.
	house.house_condition = 1.0
	summary = society.process_season("WINTER", 1)
	check(approx(house.house_condition, 0.97), "winter wears the house by 0.03 (%.3f)" % house.house_condition)
	# Overcrowding adds extra wear.
	var crowded := make_society(22, true)
	set_all_average(crowded)
	add_extra_members(crowded, 1, 4)    # 6 residents in a capacity-5 house
	var loss_summary: Dictionary = {}
	crowded._decay_house_conditions("SPRING", loss_summary)
	check(approx(crowded.households[1].house_condition, 0.97),
		"an overcrowded house loses 0.03 in spring (%.3f)" % crowded.households[1].house_condition)
	check(approx(crowded.households[2].house_condition, 0.98), "a house within capacity loses only 0.02")
	check(approx(float(loss_summary["house_condition_loss"]), 0.03 + 0.02 * 3),
		"decay summary sums every house")
	crowded.free()
	# Direct repair: wood + coins, recorded, capped at 1.0.
	society.treasury.transfer("treasury", "house_1", 2000, "test_grant")
	house.stock = {"food": 100.0, "wood": 10.0, "stone": 0.0}
	house.house_condition = 0.70
	var house_before := society.treasury.balance("house_1")
	var treasury_before := society.treasury.balance("treasury")
	var ledger_before := society.treasury.ledger.size()
	check(society.repair_house(house), "household with wood and coins repairs its house")
	check(approx(house.house_condition, 0.85), "repair restores 0.15 condition (%.3f)" % house.house_condition)
	check(approx(float(house.stock["wood"]), 9.0), "repair consumes 1 wood")
	check(society.treasury.balance("house_1") == house_before - 500 and society.treasury.balance("treasury") == treasury_before + 500,
		"repair costs 5.00 coins paid to the treasury")
	check(society.treasury.ledger.size() == ledger_before + 1 and society.treasury.ledger[-1]["reason"] == "house_repair",
		"repair is a ledger transfer with reason house_repair")
	check(society.house_repair_records.size() == 1 and approx(float(society.house_repair_records[0]["gain"]), 0.15),
		"repair is recorded")
	check(society.repair_house(house) and approx(house.house_condition, 1.0),
		"a second repair caps the condition at 1.0")
	check(not society.repair_house(house) and approx(float(house.stock["wood"]), 8.0),
		"a sound house is never repaired again (no extra wood spent)")
	# Refusals: no wood, no coins.
	house.house_condition = 0.5
	house.stock["wood"] = 0.0
	var coins_before := society.treasury.balance("house_1")
	check(not society.repair_house(house) and society.treasury.balance("house_1") == coins_before,
		"repair is refused without wood and charges nothing")
	house.stock["wood"] = 5.0
	society.treasury.transfer("house_1", "treasury", society.treasury.balance("house_1"), "test_drain")
	check(not society.repair_house(house) and approx(house.house_condition, 0.5),
		"repair is refused without coins and leaves the condition unchanged")
	# Automatic priority-3 maintenance during the settlement.
	var auto := make_society(23, true)
	set_all_average(auto)
	dress(auto, 1, false)
	var auto_house: HouseholdData = auto.households[1]
	auto_house.stock = {"food": 100.0, "wood": 10.0, "stone": 0.0}
	auto.treasury.transfer("treasury", "house_1", 500, "test_grant")
	auto_house.house_condition = 0.70
	var auto_summary := {"house_repairs": 0}
	auto._decay_house_conditions("SPRING", auto_summary)
	auto._household_purchases("SPRING", auto_summary)
	check(int(auto_summary["house_repairs"]) == 1, "household below 0.75 repairs its house automatically")
	check(approx(auto_house.house_condition, 0.83),
		"automatic repair: 0.70 - 0.02 decay + 0.15 gain (%.3f)" % auto_house.house_condition)
	check(auto.treasury.balance("house_1") == 0 and approx(float(auto_house.stock["wood"]), 9.0),
		"automatic repair spends the 5 coins and 1 wood")
	check(auto.house_repair_records.size() == 1, "automatic repair is recorded")
	# A house above the threshold is left alone even with money.
	auto.treasury.transfer("treasury", "house_1", 5000, "test_grant")
	auto_house.house_condition = 0.90
	var second_summary := {"house_repairs": 0}
	auto._household_purchases("SPRING", second_summary)
	check(int(second_summary["house_repairs"]) == 0 and approx(auto_house.house_condition, 0.90),
		"a house above 0.75 is not repaired")
	auto.free()
	society.free()


# ------------------------------------------------------------------ 2. housing score and living standard

func test_housing_score_and_living_standard() -> void:
	var society := make_society(24, true)
	set_all_average(society)
	var house: HouseholdData = society.households[1]
	check(approx(society.housing_score(house), 60.0),
		"sound level-1 house without goods scores 60 (%.1f)" % society.housing_score(house))
	house.house_condition = 0.5
	check(approx(society.housing_score(house), 40.0), "half-worn house loses 20 housing points")
	house.house_condition = 1.0
	add_extra_members(society, 1, 4)    # 6 residents > capacity 5
	check(approx(society.housing_score(house), 50.0),
		"one resident over capacity halves the space share (%.1f)" % society.housing_score(house))
	society.free()
	# Housing score is separate from wealth: rich but damaged and crowded stays low.
	var rich_society := make_society(25, true)
	set_all_average(rich_society)
	var rich: HouseholdData = rich_society.households[1]
	rich.stock = {"food": 200.0, "wood": 20.0, "stone": 0.0}
	rich_society.treasury.transfer("treasury", "house_1", 50000, "test_grant")
	rich_society.assign_job(1, &"woodcutter")
	rich_society.assign_job(2, &"farmer")
	rich_society.assign_tool(1, rich_society.grant_item(1, &"tool_axe"))
	rich_society.assign_tool(2, rich_society.grant_item(1, &"tool_hoe"))
	dress(rich_society, 1, true)
	for def_id in [&"furniture_bed", &"furniture_pot", &"furniture_blanket", &"furniture_chest"]:
		rich_society.grant_item(1, def_id)
	check(rich_society.compute_living_standard(rich) == 4,
		"the same household in a sound level-1 house reaches Prosperous (4)")
	rich.house_condition = 0.2
	add_extra_members(rich_society, 1, 4)
	for guest_id in [900, 901, 902, 903]:
		rich_society.equip_clothing(guest_id, rich_society.grant_item(1, &"clothing_tunic"))
		rich_society.equip_clothing(guest_id, rich_society.grant_item(1, &"clothing_shoes"))
		rich_society.equip_clothing(guest_id, rich_society.grant_item(1, &"clothing_cloak"))
	var score := rich_society.housing_score(rich)
	check(score < 40.0, "rich but damaged and overcrowded house scores low (%.1f)" % score)
	check(rich_society.compute_living_standard(rich) == 2,
		"500 coins cannot buy a high living standard in a poor house (tier %d)" % rich_society.compute_living_standard(rich))
	rich.house_condition = 1.0
	rich.member_ids = [1, 2]
	check(rich_society.compute_living_standard(rich) == 4, "repairing and uncrowding restores Prosperous (4)")
	rich.house_level = 2
	check(rich_society.compute_living_standard(rich) == 5,
		"a sound level-2 house with all goods reaches Wealthy (5)")
	rich_society.free()
	# Housing thresholds gate tiers 3 and 4.
	var tiers := make_society(26, true)
	set_all_average(tiers)
	var home: HouseholdData = tiers.households[1]
	home.stock = {"food": 100.0, "wood": 20.0, "stone": 0.0}
	dress(tiers, 1, true)
	tiers.assign_job(1, &"woodcutter")
	tiers.assign_tool(1, tiers.grant_item(1, &"tool_axe"))
	tiers.grant_item(1, &"furniture_bed")
	tiers.grant_item(1, &"furniture_pot")
	tiers.treasury.transfer("treasury", "house_1", 1000, "test_grant")
	check(tiers.compute_living_standard(home) == 3, "sound house with two fixtures and savings is Comfortable (3)")
	home.house_condition = 0.5
	check(tiers.compute_living_standard(home) == 2,
		"a worn house drops the same household back to Basic (2)")
	home.house_condition = 1.0
	tiers.grant_item(1, &"furniture_blanket")
	tiers.grant_item(1, &"furniture_chest")
	tiers.treasury.transfer("treasury", "house_1", 4000, "test_grant")
	check(tiers.compute_living_standard(home) == 4, "sound house with all fixtures is Prosperous (4)")
	home.house_condition = 0.5    # score 20 + 20 + 15 + 5 = 60 < 70
	check(tiers.compute_living_standard(home) == 3, "a half-worn house caps the same household at Comfortable (3)")
	tiers.free()


# ------------------------------------------------------------------ 3. well-fed baseline and quality of life

func test_well_fed_baseline_and_indicators() -> void:
	var society := make_society(27, true)
	set_all_average(society)
	set_stock(society, 100.0, 20.0)
	assign_jobs(society)
	dress(society, 1, true)
	var summary := society.process_season("SPRING", 1)
	var worker: PersonData = society.persons[1]
	check(approx(worker.hunger, 0.0), "a fed person stays at hunger 0")
	check(approx(worker.warmth, 99.8),
		"warmth stays near 100 with clothing and a sound house (%.2f)" % worker.warmth)
	check(approx(worker.health, 100.0), "health stays 100 when needs are met")
	check(approx(PersonNeeds.work_factor(worker), 1.0), "a well-fed rested worker has work factor exactly 1.0")
	check(approx(worker.fatigue, 12.5), "a worker's fatigue moves halfway toward 25 (%.2f)" % worker.fatigue)
	check(approx(worker.social_need, 73.75),
		"social need moves a quarter toward the household target 85 (%.2f)" % worker.social_need)
	check(approx(worker.personal_satisfaction, PersonNeeds.satisfaction(worker, true)),
		"personal satisfaction matches the needs formula (%.2f)" % worker.personal_satisfaction)
	check(worker.personal_satisfaction > 85.0, "well-fed village life gives high personal satisfaction")
	var other: PersonData = society.persons[3]
	var other_clothed := society.has_usable_clothing(other, &"BODY_CLOTHING") and society.has_usable_clothing(other, &"FOOTWEAR")
	check(approx(other.personal_satisfaction, PersonNeeds.satisfaction(other, other_clothed)),
		"every person's satisfaction follows the needs formula (%.2f)" % other.personal_satisfaction)
	check(PersonNeeds.satisfaction(other, false) < PersonNeeds.satisfaction(other, true),
		"missing clothing lowers the satisfaction score by the clothing penalty")
	# Quality-of-life indicators.
	check(summary.has("quality_of_life"), "season summary includes village quality-of-life indicators")
	var qol: Dictionary = society.village_quality_of_life()
	for key in ["hunger", "fatigue", "warmth", "health", "social_need", "personal_satisfaction",
			"household_satisfaction", "house_condition", "housing_score", "living_standard"]:
		check(qol.has(key), "quality-of-life has %s" % key)
	check(int(qol["population"]) == 8 and int(qol["households"]) == 4,
		"indicators cover 8 people and 4 households")
	check(approx(float(qol["hunger"]), 0.0) and approx(float(qol["health"]), 100.0),
		"average hunger is 0 and average health 100")
	check(approx(float(qol["house_condition"]), 0.98, 0.0001),
		"average house condition reflects the spring decay (%.3f)" % float(qol["house_condition"]))
	var housing_sum := 0.0
	for household in society.households.values():
		housing_sum += society.housing_score(household)
	check(approx(float(qol["housing_score"]), housing_sum / 4.0), "housing score indicator is the household average")
	check(float(qol["personal_satisfaction"]) >= 0.0 and float(qol["personal_satisfaction"]) <= 100.0,
		"personal satisfaction indicator stays in 0..100")
	# A non-worker (no job) has the lower fatigue target.
	society.assign_job(2, &"")
	society.process_season("SUMMER", 2)
	var idle: PersonData = society.persons[2]
	check(approx(idle.fatigue, 11.25),
		"a non-worker's fatigue moves from 12.5 halfway toward the idle target 10 (%.2f)" % idle.fatigue)
	check(idle.fatigue < society.persons[1].fatigue, "a non-worker is less tired than a worker")
	society.free()


# ------------------------------------------------------------------ 4. hunger, work penalty and death risk

func test_hunger_output_and_health_risk() -> void:
	# Pure work-factor curve.
	var person := PersonData.new()
	check(approx(PersonNeeds.work_factor(person), 1.0), "default needs give work factor 1.0")
	person.hunger = 50.0
	check(approx(PersonNeeds.work_factor(person), 1.0), "hunger up to 50 does not reduce output yet")
	person.hunger = 75.0
	check(approx(PersonNeeds.work_factor(person), 0.825), "hunger 75 reduces output by 17.5%% (%.3f)" % PersonNeeds.work_factor(person))
	person.hunger = 100.0
	check(approx(PersonNeeds.work_factor(person), 0.65), "starvation (hunger 100) costs 35%% output")
	person.hunger = 0.0
	person.fatigue = 80.0
	check(approx(PersonNeeds.work_factor(person), 0.925), "fatigue 80 costs 7.5%% output")
	person.fatigue = 0.0
	person.warmth = 10.0
	check(approx(PersonNeeds.work_factor(person), 0.90), "freezing (warmth 10) costs 10%% output")
	person.warmth = 100.0
	person.health = 25.0
	check(approx(PersonNeeds.work_factor(person), 0.825), "health 25 costs 17.5%% output")
	person.health = 100.0
	check(approx(PersonNeeds.work_factor(person), 1.0), "all needs met restores the factor to 1.0")
	# Death risk: unchanged at full health, higher at poor health.
	check(approx(PersonNeeds.death_chance_modifier(person), 0.0), "full health adds no death risk")
	person.health = 50.0
	check(approx(PersonNeeds.death_chance_modifier(person), 0.06), "health 50 adds 6%% seasonal death risk")
	# Hunger grows gradually through consecutive short seasons.
	var society := make_society(28, true)
	set_all_average(society)
	assign_jobs(society)
	var poor: HouseholdData = society.households[1]
	var worker: PersonData = society.persons[1]
	poor.stock = {"food": 0.0, "wood": 20.0, "stone": 0.0}
	society.market.trader_bought["food"] = float(Market.TRADER_LIMITS.get("food", 200))
	var first := society.process_season("SPRING", 1)
	check(approx(worker.hunger, 50.0),
		"one empty-larder season raises hunger to 50 (%.2f)" % worker.hunger)
	check(approx(worker.health, 100.0), "health is untouched at hunger 50")
	check(poor.satisfaction < 70.0, "the household satisfaction model still records the shortage (%.2f)" % poor.satisfaction)
	poor.stock["food"] = 0.0
	society.market.trader_bought["food"] = float(Market.TRADER_LIMITS.get("food", 200))
	society.process_season("SUMMER", 1)
	check(approx(worker.hunger, 75.0),
		"a second short season raises hunger to 75 (%.2f)" % worker.hunger)
	check(worker.health < 100.0, "chronic hunger starts to erode health (%.2f)" % worker.health)
	check(PersonNeeds.work_factor(worker) < 1.0, "a chronically hungry worker is less productive")
	# Integration: the same settlement produces less wood from a hungry worker.
	var fed := make_society(29, true)
	var hungry := make_society(29, true)
	for s in [fed, hungry]:
		set_all_average(s)
		set_stock(s, 100.0, 20.0)
		dress(s, 1, true)
		s.assign_job(1, &"woodcutter")
	hungry.persons[1].hunger = 80.0
	var fed_summary := fed.process_season("SPRING", 1)
	var hungry_summary := hungry.process_season("SPRING", 1)
	var fed_wood := float(fed_summary["production"].get("wood", 0.0))
	var hungry_wood := float(hungry_summary["production"].get("wood", 0.0))
	check(fed_wood > 0.0 and approx(hungry_wood, fed_wood * (1.0 - 30.0 / 50.0 * 0.35), 0.0001),
		"hunger 80 cuts the woodcutter's output by 21%% (%.2f vs %.2f)" % [hungry_wood, fed_wood])
	check(approx(fed.persons[1].hunger, 0.0), "the fed worker's hunger returns to 0 after the season")
	fed.free()
	hungry.free()
	# Partial ration: half food gives hunger 25 after settlement.
	var half := make_society(30, true)
	set_all_average(half)
	set_stock(half, 100.0, 20.0)
	half.households[1].stock["food"] = 10.0    # half of the 20 needed for two adults
	half.market.trader_bought["food"] = float(Market.TRADER_LIMITS.get("food", 200))
	half.process_season("SPRING", 1)
	check(approx(half.persons[1].hunger, 25.0),
		"a half ration moves hunger halfway to 50 (%.2f)" % half.persons[1].hunger)
	check(approx(half.persons[2].hunger, 25.0), "the partner has the same partial-ration hunger")
	half.free()
	society.free()


# ------------------------------------------------------------------ 5. warmth, clothing, social need and health

func test_warmth_clothing_social_and_health() -> void:
	var society := make_society(31, true)
	set_all_average(society)
	set_stock(society, 100.0, 20.0)
	dress(society, 1, true)     # dressed household with cloak
	dress(society, 2, true)
	dress(society, 4, true)
	# Household 3 has no clothes and no fuel in winter.
	society.households[3].stock = {"food": 100.0, "wood": 0.0, "stone": 0.0}
	society.households[4].stock = {"food": 100.0, "wood": 20.0, "stone": 0.0}
	society.market.trader_bought["wood"] = float(Market.TRADER_LIMITS.get("wood", 100))
	society.process_season("WINTER", 1)
	var cold_person: PersonData = society.persons[5]     # household 3, no fuel, no clothes
	var warm_person: PersonData = society.persons[7]     # household 4, fuel, dressed
	check(approx(cold_person.warmth, 62.2),
		"winter without fuel, cloak or body clothing drops warmth to 62.2 (%.2f)" % cold_person.warmth)
	check(approx(warm_person.warmth, 99.7),
		"a fuelled, dressed household keeps warmth near 100 (%.2f)" % warm_person.warmth)
	check(cold_person.warmth < warm_person.warmth, "the winter fuel shortage lowers warmth (scenario 10)")
	check(cold_person.personal_satisfaction < warm_person.personal_satisfaction,
		"cold lowers personal satisfaction")
	# Autumn: fuel shortfall alone costs 35, a missing cloak another 15.
	var autumn := make_society(32, true)
	set_all_average(autumn)
	set_stock(autumn, 100.0, 20.0)
	dress(autumn, 1, true)
	dress(autumn, 2, true)
	autumn.households[1].stock["wood"] = 0.0    # dressed with cloak, no fuel
	autumn.households[2].stock["wood"] = 0.0    # no clothes, no fuel
	autumn.persons[3].clothing_slots.clear()
	autumn.persons[4].clothing_slots.clear()
	autumn.market.trader_bought["wood"] = float(Market.TRADER_LIMITS.get("wood", 100))
	autumn.process_season("AUTUMN", 1)
	check(approx(autumn.persons[1].warmth, 82.3),
		"autumn without fuel costs 17.5 warmth even with a cloak (%.2f)" % autumn.persons[1].warmth)
	check(approx(autumn.persons[3].warmth, 69.8),
		"without cloak and body clothing autumn warmth falls to 69.8 (%.2f)" % autumn.persons[3].warmth)
	check(autumn.persons[3].warmth < autumn.persons[1].warmth, "missing clothing adds cold stress")
	# Social need: church and company raise it; living alone lowers it.
	var church := make_society(33, true)
	set_all_average(church)
	set_stock(church, 100.0, 20.0)
	church.has_church = true
	church.process_season("SPRING", 1)
	check(approx(church.persons[1].social_need, 76.25),
		"a couple with an open church moves social need toward 95 (%.2f)" % church.persons[1].social_need)
	var lonely := make_society(34, true)
	set_all_average(lonely)
	set_stock(lonely, 100.0, 20.0)
	var home: HouseholdData = lonely.households[1]
	home.member_ids = [1]        # person 1 now lives alone
	lonely.persons[1].partner_id = -1
	lonely.persons[2].alive = false
	lonely.persons[2].household_id = -1
	lonely.process_season("SPRING", 1)
	check(approx(lonely.persons[1].social_need, 66.25),
		"living alone moves social need toward 55 (%.2f)" % lonely.persons[1].social_need)
	# Health recovery and decay through _apply_person_needs.
	var sick := PersonData.new()
	sick.age = 25
	sick.hunger = 80.0
	sick.warmth = 100.0
	sick.fatigue = 0.0
	sick.health = 100.0
	church._apply_person_needs(sick, church.households[1], "SPRING", 0.0, true)
	check(approx(sick.hunger, 90.0), "hunger moves halfway toward 100 (%.2f)" % sick.hunger)
	check(approx(sick.health, 96.0), "hunger 90 costs 4 health (%.2f)" % sick.health)
	var recovering := PersonData.new()
	recovering.age = 25
	recovering.hunger = 10.0
	recovering.warmth = 80.0
	recovering.fatigue = 20.0
	recovering.health = 50.0
	church._apply_person_needs(recovering, church.households[1], "SPRING", 1.0, true)
	check(approx(recovering.health, 54.0), "adequate food, warmth and rest restore 4 health (%.2f)" % recovering.health)
	var freezing := PersonData.new()
	freezing.age = 25
	freezing.warmth = 0.0
	freezing.health = 80.0
	church._apply_person_needs(freezing, church.households[1], "WINTER", 1.0, false)
	check(approx(freezing.warmth, 12.3) and approx(freezing.health, 78.23),
		"freezing in winter (warmth 12.3) costs 1.77 health (%.2f, %.2f)" % [freezing.warmth, freezing.health])
	# A healer speeds recovery and lowers the death chance of a frail elder.
	var elder: PersonData = church.persons[1]
	elder.age = 65
	elder.health = 50.0
	church.has_healer = false
	var chance_weak := church.death_chance(elder, "SPRING")
	elder.health = 100.0
	var chance_healthy := church.death_chance(elder, "SPRING")
	check(approx(chance_healthy, 0.11) and approx(chance_weak, 0.17),
		"poor health raises the age-65 death chance from 11%% to 17%% (%.3f vs %.3f)" % [chance_healthy, chance_weak])
	church.has_healer = true
	var frail := PersonData.new()
	frail.age = 25
	frail.hunger = 10.0
	frail.warmth = 80.0
	frail.fatigue = 20.0
	frail.health = 50.0
	church._apply_person_needs(frail, church.households[1], "SPRING", 1.0, true)
	check(approx(frail.health, 56.0), "a healer raises recovery to 6 health (%.2f)" % frail.health)
	church.free()
	lonely.free()
	autumn.free()
	society.free()


# ------------------------------------------------------------------ 6. full daily routines

func test_full_daily_routines() -> void:
	var society := make_society(35, true)
	set_all_average(society)
	set_stock(society, 100.0, 20.0)
	society.assign_job(1, &"woodcutter")    # worker in household 1
	# person 2 stays idle -> household 1 shopper; person 4 idle, devout -> worship when church open.
	society.persons[4].attributes["religiousness"] = 85
	society.persons[3].attributes["religiousness"] = 20
	var child := PersonData.new()
	child.id = 950
	child.name = "Child"
	child.age = 10
	child.household_id = 2
	child.alive = true
	society.persons[child.id] = child
	society.households[2].member_ids.append(child.id)
	society.begin_season("SPRING", 1)
	# Legacy phases stay exactly as before.
	society.set_schedule_time(5.0)
	check(society.persons[1].current_activity == &"EATING", "5 s: breakfast at home")
	society.set_schedule_time(25.0)
	check(society.persons[1].current_activity == &"TRAVELLING", "25 s: worker travels")
	society.set_schedule_time(50.0)
	check(society.persons[1].current_activity == &"WORKING", "50 s: worker works")
	check(society.persons[2].current_activity == &"IDLE", "50 s: idle adult stays idle")
	society.set_schedule_time(90.0)
	check(society.persons[1].current_activity == &"EATING", "90 s: midday meal")
	society.set_schedule_time(120.0)
	check(society.persons[1].current_activity == &"WORKING", "120 s: afternoon work")
	# Evening: meal first, then rest / shopping / worship / chores / socialising.
	society.set_schedule_time(142.0)
	check(society.persons[1].current_activity == &"EATING", "142 s: evening meal at home for the worker")
	check(approx(society.persons[1].meals_eaten, 10.0),
		"evening meal finishes the day's ration (%.1f)" % society.persons[1].meals_eaten)
	society.set_schedule_time(150.0)
	check(society.persons[1].current_activity == &"RESTING", "150 s: worker rests at home")
	check(society.persons[2].current_activity == &"SHOPPING",
		"150 s: the household's idle adult goes shopping")
	check(society.persons[3].current_activity == &"SHOPPING",
		"150 s: the lowest-id idle adult of household 2 is its shopper")
	check(society.persons[4].current_activity == &"HOUSEHOLD_TASK",
		"150 s: devout non-worker does chores while the church is closed")
	society.has_church = true
	society._schedule_key = ""
	society.set_schedule_time(150.0)
	check(society.persons[4].current_activity == &"WORSHIP",
		"150 s: devout non-worker worships when the church is open")
	check(society.persons[6].current_activity == &"HOUSEHOLD_TASK",
		"150 s: a non-devout idle adult of another household does chores")
	check(society.persons[950].current_activity == &"HOUSEHOLD_TASK", "150 s: a child helps with household tasks")
	society.set_schedule_time(156.0)
	check(society.persons[6].current_activity == &"SOCIALIZING", "156 s: chores give way to socialising")
	check(society.persons[950].current_activity == &"SOCIALIZING", "156 s: children socialise in the evening")
	check(society.persons[2].current_activity == &"SHOPPING", "156 s: the shopper is still at the market")
	check(society.persons[4].current_activity == &"WORSHIP", "156 s: worship lasts through the evening")
	check(society.persons[1].current_activity == &"RESTING", "156 s: the worker keeps resting")
	society.set_schedule_time(170.0)
	var all_sleep := true
	for person in society.persons.values():
		if person.alive and not person.departed and person.current_activity != &"SLEEPING":
			all_sleep = false
	check(all_sleep, "170 s: everyone sleeps")
	# The activity clock refreshes inside the HOME phase without re-serving meals.
	society.set_schedule_time(142.0)
	check(society.persons[1].current_activity == &"EATING", "moving back inside HOME refreshes the activity")
	check(approx(society.persons[1].meals_eaten, 10.0), "re-entering HOME never eats the ration twice")
	# Worker households without an idle adult have no shopper.
	var busy := make_society(36, true)
	set_all_average(busy)
	set_stock(busy, 100.0, 20.0)
	busy.assign_job(1, &"woodcutter")
	busy.assign_job(2, &"farmer")
	busy.begin_season("SPRING", 1)
	busy.set_schedule_time(150.0)
	check(busy.persons[1].current_activity == &"RESTING" and busy.persons[2].current_activity == &"RESTING",
		"a household where both adults work has no evening shopper")
	busy.free()
	society.free()


func test_routine_visual_targets() -> void:
	var society := make_society(37, true)
	set_all_average(society)
	set_stock(society, 100.0, 20.0)
	society.assign_job(1, &"woodcutter")
	society.persons[4].attributes["religiousness"] = 85
	society.has_church = true
	var manager := WorkerVisualManager.new()
	root.add_child(manager)
	manager.setup(society, null)
	await process_frame
	check(manager.workers.has(2) and manager.workers.has(4), "visual bodies exist for the shopper and the devout villager")
	var shopper: WorkerVisual = manager.workers[2]
	var devout: WorkerVisual = manager.workers[4]
	society.begin_season("SPRING", 1)
	society.set_schedule_time(150.0)
	var shopper_target := manager.market_spot_for(society.persons[2])
	var church_target := manager.church_spot_for(society.persons[4])
	check(shopper_target.distance_to(WorkerVisualManager.MARKET_POS) < 6.0,
		"the shopping target is at the market (%.1f m)" % shopper_target.distance_to(WorkerVisualManager.MARKET_POS))
	check(church_target.distance_to(WorkerVisualManager.CHURCH_POS) < 6.0,
		"the worship target is at the church (%.1f m)" % church_target.distance_to(WorkerVisualManager.CHURCH_POS))
	manager.update_visuals(60.0, 150.0)
	manager.update_visuals(0.1, 150.0)
	check(Vector2(shopper.position.x, shopper.position.z).distance_to(shopper_target) < 0.3,
		"the shopper walks to the market in the evening")
	check(Vector2(devout.position.x, devout.position.z).distance_to(church_target) < 0.3,
		"the devout villager walks to the church in the evening")
	check(shopper._current_anim == &"idle" and devout._current_anim == &"idle",
		"shopping and worship use the idle stance on arrival")
	manager.queue_free()
	society.free()
	await process_frame


# ------------------------------------------------------------------ 7. save/load and visible/off-screen equivalence

func test_save_load_and_equivalence() -> void:
	# Mid-season save/load keeps needs, house condition and repair records.
	var society := make_society(38, true)
	set_all_average(society)
	set_stock(society, 100.0, 20.0)
	assign_jobs(society)
	dress(society, 1, true)
	society.households[1].house_condition = 0.70
	society.treasury.transfer("treasury", "house_1", 500, "test_grant")
	society.begin_season("SPRING", 1)
	society.set_schedule_time(5.0)
	var first_summary := society.process_season("SPRING", 1)
	check(int(first_summary["house_repairs"]) >= 1, "settlement repaired the worn house automatically")
	var copy := make_society(99, true)
	copy.from_dict(JSON.parse_string(JSON.stringify(society.to_dict())))
	var needs_ok := true
	for person_id in society.persons:
		var a: PersonData = society.persons[person_id]
		var b: PersonData = copy.persons.get(person_id)
		if b == null or not approx(a.hunger, b.hunger, 0.0001) or not approx(a.fatigue, b.fatigue, 0.0001) \
				or not approx(a.warmth, b.warmth, 0.0001) or not approx(a.health, b.health, 0.0001) \
				or not approx(a.social_need, b.social_need, 0.0001) \
				or not approx(a.personal_satisfaction, b.personal_satisfaction, 0.0001):
			needs_ok = false
	check(needs_ok, "save/load preserves hunger, fatigue, warmth, health, social need and personal satisfaction")
	var house_ok := true
	for household_id in society.households:
		var a: HouseholdData = society.households[household_id]
		var b: HouseholdData = copy.households.get(household_id)
		if b == null or not approx(a.house_condition, b.house_condition, 0.0001) \
				or a.living_standard != b.living_standard:
			house_ok = false
	check(house_ok, "save/load preserves house condition and living standard")
	check(copy.house_repair_records.size() == society.house_repair_records.size()
		and copy.house_repair_records.size() > 0, "save/load preserves house repair records")
	# Next season after load matches exactly (no double repair, no double needs change).
	society.begin_season("SUMMER", 1)
	copy.begin_season("SUMMER", 1)
	var original_next := society.process_season("SUMMER", 1)
	var copy_next := copy.process_season("SUMMER", 1)
	check(int(original_next["house_repairs"]) == int(copy_next["house_repairs"])
		and original_next["household_coins"] == copy_next["household_coins"],
		"the next season after load matches the original (coins and repairs)")
	check(copy.house_repair_records.size() == society.house_repair_records.size(),
		"no repair is applied twice after load")
	var next_ok := true
	for person_id in society.persons:
		var a: PersonData = society.persons[person_id]
		var b: PersonData = copy.persons.get(person_id)
		if b == null or not approx(a.hunger, b.hunger, 0.0001) or not approx(a.warmth, b.warmth, 0.0001) \
				or not approx(a.health, b.health, 0.0001):
			next_ok = false
	check(next_ok, "needs after the next season match the original")
	society.free()
	copy.free()
	# Visible (day-run) and off-screen (settlement-only) villages match with needs active.
	var near := make_society(39, true)
	var far := make_society(39, true)
	for s in [near, far]:
		set_all_average(s)
		assign_jobs(s)
		dress(s, 1, true)
	for step in 6:
		var season: String = SEASONS[step % 4]
		var year := 1 + step / 4
		if step == 2:
			# A shortage season exercises hunger and cold on both paths.
			near.households[1].stock["food"] = 6.0
			far.households[1].stock["food"] = 6.0
		near.begin_season(season, year)
		near.set_schedule_time(5.0)
		near.set_schedule_time(90.0)
		near.set_schedule_time(142.0)
		near.set_schedule_time(150.0)
		near.process_season(season, year)
		far.process_season(season, year)
		var mismatch := ""
		for person_id in near.persons:
			var a: PersonData = near.persons[person_id]
			var b: PersonData = far.persons.get(person_id)
			if b == null or not approx(a.hunger, b.hunger, 0.0001) or not approx(a.fatigue, b.fatigue, 0.0001) \
					or not approx(a.warmth, b.warmth, 0.0001) or not approx(a.health, b.health, 0.0001) \
					or not approx(a.social_need, b.social_need, 0.0001) \
					or not approx(a.personal_satisfaction, b.personal_satisfaction, 0.0001):
				mismatch = "person %d" % person_id
		for household_id in near.households:
			var a: HouseholdData = near.households[household_id]
			var b: HouseholdData = far.households.get(household_id)
			if b == null or not approx(a.house_condition, b.house_condition, 0.0001) \
					or a.living_standard != b.living_standard or not approx(a.satisfaction, b.satisfaction, 0.0001):
				mismatch = "household %d" % household_id
		check(mismatch == "", "visible and off-screen needs match in %d %s%s" % [
			year, season, "" if mismatch == "" else " (%s)" % mismatch])
	check(near.house_repair_records.size() == far.house_repair_records.size(),
		"visible and off-screen villages record the same repairs")
	# Determinism: same seed and inputs give the same needs.
	var first := make_society(40, true)
	var second := make_society(40, true)
	for s in [first, second]:
		set_all_average(s)
		set_stock(s, 100.0, 20.0)
		assign_jobs(s)
		s.process_season("SPRING", 1)
	var same := true
	for person_id in first.persons:
		var a: PersonData = first.persons[person_id]
		var b: PersonData = second.persons[person_id]
		if not approx(a.hunger, b.hunger) or not approx(a.fatigue, b.fatigue) \
				or not approx(a.warmth, b.warmth) or not approx(a.health, b.health) \
				or not approx(a.social_need, b.social_need) or not approx(a.personal_satisfaction, b.personal_satisfaction):
			same = false
	check(same, "same seed and inputs give identical needs")
	first.free()
	second.free()
	near.free()
	far.free()


# ------------------------------------------------------------------ 8. society panel shows the new state

func test_panel_shows_housing_and_needs() -> void:
	var society := make_society(41, true)
	set_all_average(society)
	set_stock(society, 100.0, 20.0)
	assign_jobs(society)
	society.process_season("SPRING", 1)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var panel := SocietyPanel.new()
	layer.add_child(panel)
	panel.setup(society)
	await process_frame
	var household_row: HBoxContainer = null
	var person_row: HBoxContainer = null
	for child in panel.find_children("*", "HBoxContainer", true, false):
		if child.has_meta("household_id") and int(child.get_meta("household_id")) == 1:
			household_row = child as HBoxContainer
		if child.has_meta("person_id") and int(child.get_meta("person_id")) == 1:
			person_row = child as HBoxContainer
	check(household_row != null and person_row != null, "panel builds household and person rows")
	var house_name := household_row.find_child("HouseName", true, false) as Label
	check(house_name != null and house_name.tooltip_text.contains("condition")
		and house_name.tooltip_text.contains("housing score"),
		"household tooltip shows house condition and housing score")
	var house_icon := household_row.find_child("HouseIcon", true, false) as TextureRect
	check(house_icon != null and house_icon.tooltip_text.contains("House condition"),
		"house icon carries the condition tooltip")
	var personal := person_row.find_child("PersonalMood", true, false) as Label
	check(personal != null and personal.text != "", "person row shows personal satisfaction")
	var name_label := person_row.find_child("NameLabel", true, false) as Label
	check(name_label != null and name_label.tooltip_text.contains("hunger")
		and name_label.tooltip_text.contains("warmth"), "person tooltip lists the personal needs")
	panel.queue_free()
	layer.queue_free()
	society.free()
	await process_frame


func _init() -> void:
	test_house_condition_decay_and_repair()
	test_housing_score_and_living_standard()
	test_well_fed_baseline_and_indicators()
	test_hunger_output_and_health_risk()
	test_warmth_clothing_social_and_health()
	test_full_daily_routines()
	await test_routine_visual_targets()
	test_save_load_and_equivalence()
	await test_panel_shows_housing_and_needs()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
