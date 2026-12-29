extends SceneTree
## Headless rule checks for M03: Closed Living Economy §23 invariants
## (currency, inventory, production, simulation), clothing, tools, purchases,
## living standards, daily routine and save/load.
## Run: godot --headless --path . --script res://tests/test_economy.gd

var checks: int = 0
var failures: int = 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label)


func make_society(seed_value: int, with_stock: bool) -> PopulationManager:
	var society := PopulationManager.new()
	society.setup(seed_value, with_stock)
	return society


func set_average(person: PersonData, religiousness: float = 50.0) -> void:
	person.age = 25
	person.attributes = {
		"strength": 50, "speed": 50, "technical": 50, "intellect": 50, "resilience": 50,
		"literacy": 0, "knowledge": 50, "religiousness": int(religiousness),
	}
	person.skills = {}
	person.pregnant = false


func set_all_average(society: PopulationManager) -> void:
	for person in society.persons.values():
		if person.alive:
			set_average(person)


func assign_table_jobs(society: PopulationManager) -> void:
	var plan: Array[StringName] = [
		&"woodcutter", &"farmer", &"quarryman", &"farmer",
		&"builder", &"farmer", &"guard", &"farmer",
	]
	for index in plan.size():
		society.assign_job(index + 1, plan[index])


func count_items(society: PopulationManager, owner_id: int, category: String = "") -> int:
	var count := 0
	for inst in society.items.values():
		if inst.owner_id != owner_id:
			continue
		if category == "":
			count += 1
			continue
		var def: ItemDefinition = society.item_definitions.get(inst.definition_id)
		if def != null and def.category == StringName(category):
			count += 1
	return count


func test_currency_invariants() -> void:
	var society := make_society(1, true)
	set_all_average(society)
	assign_table_jobs(society)
	society.treasury.transfer("treasury", "house_1", 10000, "test_grant")
	var tunic_price: int = int(society.item_definitions[&"clothing_tunic"].base_price)
	var village_before := society.treasury.total_village_coins()
	var house_before := society.treasury.balance("house_1")
	var trader_before := society.treasury.balance("trader")
	var tunic := society.household_buy_item(1, &"clothing_tunic")
	check(tunic >= 0, "household buys a tunic from market stock")
	check(society.treasury.balance("house_1") == house_before - tunic_price, "buyer account decreases by the price")
	check(society.treasury.balance("trader") == trader_before + tunic_price, "seller account increases by the price")
	check(society.treasury.total_village_coins() + society.treasury.balance("trader") == village_before + trader_before,
		"external purchase moves money to the trader without creating coins")
	check(village_before - society.treasury.total_village_coins() == tunic_price, "coins leaving the village equal the external payment")
	var last_entry: Dictionary = society.treasury.ledger[society.treasury.ledger.size() - 1]
	check(str(last_entry["reason"]) == "market_purchase", "purchase recorded in the ledger with a reason")
	# Internal transfer and loan principal do not create money.
	var before_internal := society.treasury.total_village_coins()
	society.treasury.transfer("house_1", "house_2", 500, "test_internal")
	check(society.treasury.total_village_coins() == before_internal, "internal transfer between households conserves village money")
	society.lend_to_household(2, 1000)
	check(society.treasury.total_village_coins() == before_internal, "loan principal does not create money")
	# Seasonal taxes and fees are transfers to the treasury.
	var summary := society.process_season("SPRING", 1)
	check(int(summary["fees"]) > 0 and int(summary["tax"]) > 0, "season collects resource fees and sales tax")
	var fees_to_treasury := false
	for entry in society.treasury.ledger:
		if str(entry["reason"]) == "resource_fee" and str(entry["to"]) == "treasury":
			fees_to_treasury = true
	check(fees_to_treasury, "fees are transfers to the government treasury")


func test_market_stock_required() -> void:
	var society := make_society(2, true)
	set_all_average(society)
	society.treasury.transfer("treasury", "house_1", 5000, "test_grant")
	society.market.item_stock["clothing_tunic"] = 0
	var balance_before := society.treasury.balance("house_1")
	check(society.household_buy_item(1, &"clothing_tunic") == -1, "purchase refused when seller has no stock")
	check(society.treasury.balance("house_1") == balance_before, "refused purchase leaves money untouched")
	society.market.item_stock["clothing_tunic"] = 1
	check(society.household_buy_item(1, &"clothing_tunic") >= 0, "purchase succeeds when one unit is in stock")
	check(int(society.market.item_stock["clothing_tunic"]) == 0, "market stock decreases by one")
	check(society.household_buy_item(1, &"clothing_tunic") == -1, "sold-out item cannot be bought again")


func test_clothing_slots_and_equip() -> void:
	var society := make_society(3, true)
	set_all_average(society)
	society.treasury.transfer("treasury", "house_1", 10000, "test_grant")
	var first := society.household_buy_item(1, &"clothing_tunic")
	check(society.equip_clothing(1, first), "tunic equipped on person 1")
	var inst: ItemInstance = society.items[first]
	check(int(society.persons[1].clothing_slots.get("BODY_CLOTHING", -1)) == first, "slot BODY_CLOTHING points at the tunic")
	check(inst.custodian_person_id == 1 and inst.equipped_slot == &"BODY_CLOTHING", "item custody and slot recorded on the instance")
	check(not society.equip_clothing(2, first), "same garment cannot be worn by two people")
	var second := society.household_buy_item(1, &"clothing_tunic")
	check(society.equip_clothing(2, second), "second tunic equipped on person 2")
	var third := society.household_buy_item(1, &"clothing_tunic")
	check(society.equip_clothing(1, third), "replacement tunic equipped on person 1")
	check(inst.custodian_person_id == -1 and inst.equipped_slot == &"", "old garment returns to the household store")
	check(int(society.persons[1].clothing_slots["BODY_CLOTHING"]) == third, "slot updated to the new garment")
	check(society.items.size() == 3, "replacement never creates extra items")
	check(society.has_usable_clothing(society.persons[1], &"BODY_CLOTHING"), "worn tunic is usable")
	society.items[third].condition = 0.1
	check(not society.has_usable_clothing(society.persons[1], &"BODY_CLOTHING"), "badly damaged clothing is unusable")
	# All six documented slots exist.
	check(PopulationManager.CLOTHING_SLOTS == ["BODY_CLOTHING", "OUTER_CLOTHING", "FOOTWEAR", "HEADWEAR", "GLOVES", "ACCESSORY"], "six clothing slots defined")


func test_tool_assignment_and_efficiency() -> void:
	var society := make_society(4, true)
	set_all_average(society)
	var axe := society.grant_item(1, &"tool_axe")
	check(society.assign_tool(1, axe), "axe assigned to worker 1")
	check(society.persons[1].tool_instance_id == axe, "worker holds the axe")
	check(not society.assign_tool(2, axe), "same tool cannot be held by two workers")
	check(society.persons[2].tool_instance_id == -1, "second worker gets no duplicate tool")
	var woodcutter: JobDefinition = society.jobs[&"woodcutter"]
	check(absf(society.tool_efficiency(society.persons[1], woodcutter) - 1.0) < 0.001, "matching tool gives full efficiency")
	check(absf(society.tool_efficiency(society.persons[2], woodcutter) - 0.5) < 0.001, "missing tool reduces work to half")
	society.items[axe].condition = 0.0
	check(absf(society.tool_efficiency(society.persons[1], woodcutter) - 0.5) < 0.001, "broken tool is unusable")
	var pickaxe := society.grant_item(1, &"tool_pickaxe")
	check(society.assign_tool(1, pickaxe), "worker switches to a pickaxe")
	check(society.items[axe].custodian_person_id == -1, "previous tool returns to the household store")
	check(absf(society.tool_efficiency(society.persons[1], woodcutter) - 0.5) < 0.001, "wrong tool does not count as the required tool")
	var farmer: JobDefinition = society.jobs[&"farmer"]
	var child: PersonData = society.persons[1]
	child.age = 10
	check(SocietyRules.job_output(child, farmer, 70.0) == 0.0, "children under 14 give no output")


func test_transfer_goods() -> void:
	var society := make_society(5, true)
	var house_one: HouseholdData = society.households[1]
	var house_two: HouseholdData = society.households[2]
	house_one.stock = {"food": 50.0, "wood": 10.0, "stone": 0.0}
	house_two.stock = {"food": 10.0, "wood": 0.0, "stone": 0.0}
	check(society.transfer_goods(1, 2, "food", 20.0), "goods transfer between household stores")
	check(absf(float(house_one.stock["food"]) - 30.0) < 0.001 and absf(float(house_two.stock["food"]) - 30.0) < 0.001, "source decreases and destination increases by the same amount")
	check(absf(float(house_one.stock["food"]) + float(house_two.stock["food"]) - 60.0) < 0.001, "total settlement stock unchanged by transfer")
	check(not society.transfer_goods(1, 2, "food", 500.0), "transfer larger than stock is refused")
	check(absf(float(house_one.stock["food"]) - 30.0) < 0.001, "refused transfer leaves stock untouched")


func test_wear_and_repair() -> void:
	var society := make_society(6, true)
	set_all_average(society)
	society.assign_job(1, &"woodcutter")
	var tunic := society.grant_item(1, &"clothing_tunic")
	check(society.equip_clothing(1, tunic), "worker wears a tunic")
	var axe := society.grant_item(1, &"tool_axe")
	check(society.assign_tool(1, axe), "worker carries an axe")
	var house: HouseholdData = society.households[1]
	house.stock["food"] = 100.0
	house.stock["wood"] = 20.0
	society.process_season("SPRING", 1)
	var tunic_inst: ItemInstance = society.items[tunic]
	var axe_inst: ItemInstance = society.items[axe]
	check(absf(tunic_inst.condition - 0.94) < 0.001, "worn clothing loses condition per season (%.2f)" % tunic_inst.condition)
	check(absf(axe_inst.condition - 0.90) < 0.001, "used tool loses durability per season (%.2f)" % axe_inst.condition)
	# Repair consumes materials and restores condition; no second item is created.
	axe_inst.condition = 0.2
	house.stock["wood"] = 10.0
	var items_before := society.items.size()
	var summary: Dictionary = {}
	check(society.repair_tool(house, axe_inst, summary), "tool repaired with wood")
	check(absf(axe_inst.condition - 1.0) < 0.001, "repair restores condition to 1.0")
	check(absf(float(house.stock["wood"]) - 8.0) < 0.001, "repair consumes 2 wood")
	check(society.items.size() == items_before, "repair does not create a second item")
	check(not society.repair_tool(house, axe_inst, summary), "full-condition tool needs no repair")


func test_daily_schedule() -> void:
	var total := 0.0
	for phase in DailySchedule.PHASES:
		total += float(phase["end"]) - float(phase["start"])
	check(absf(total - 180.0) < 0.001, "daily phases fill the 180 s season")
	var society := make_society(7, true)
	set_all_average(society)
	society.assign_job(1, &"woodcutter")
	var worker: PersonData = society.persons[1]
	var idle: PersonData = society.persons[2]
	var expected := {
		5.0: &"EATING", 25.0: &"TRAVELLING", 50.0: &"WORKING",
		90.0: &"EATING", 120.0: &"WORKING", 150.0: &"RESTING", 170.0: &"SLEEPING",
	}
	var worker_ok := true
	for second in expected:
		society.current_phase = ""
		society.set_schedule_time(second)
		if worker.current_activity != expected[second]:
			worker_ok = false
		if not DailySchedule.ACTIVITIES.has(worker.current_activity):
			worker_ok = false
	check(worker_ok, "worker follows one activity per phase (eat/travel/work/rest/sleep)")
	society.current_phase = ""
	society.set_schedule_time(170.0)
	check(idle.current_activity == &"SLEEPING", "idle adult sleeps at night")
	society.current_phase = ""
	society.set_schedule_time(50.0)
	check(idle.current_activity == &"IDLE", "idle adult stays idle during work hours")
	# Daily routine is visual only: stocks and money never change while time passes.
	var food_before := float(society.households[1].stock["food"])
	var ledger_before := society.treasury.ledger.size()
	for step in 36:
		society.current_phase = ""
		society.set_schedule_time(step * 5.0)
	check(absf(float(society.households[1].stock["food"]) - food_before) < 0.001, "daily routine does not consume household stock")
	check(society.treasury.ledger.size() == ledger_before, "daily routine creates no transactions")
	# Seasonal accounting consumes the requirement once, not per day.
	for household in society.households.values():
		household.stock["food"] = 200.0
		household.stock["wood"] = 100.0
	var summary := society.process_season("SPRING", 1)
	var expected_food := 0.0
	for household in society.households.values():
		expected_food += society.food_need_of(household)
	check(absf(float(summary["food_eaten"]) - expected_food) < 0.001,
		"season consumes food need exactly once (%.1f)" % float(summary["food_eaten"]))
	var year_food := float(summary["food_eaten"])
	var year_expected := expected_food
	for season in ["SUMMER", "AUTUMN", "WINTER"]:
		for household in society.households.values():
			household.stock["food"] = 200.0
			household.stock["wood"] = 100.0
		var expected_season := 0.0
		for household in society.households.values():
			expected_season += society.food_need_of(household)
		year_expected += expected_season
		var s := society.process_season(season, 1)
		check(absf(float(s["food_eaten"]) - expected_season) < 0.001, "%s consumes the season need once (%.1f)" % [season, float(s["food_eaten"])])
		year_food += float(s["food_eaten"])
	check(absf(year_food - year_expected) < 0.001, "four seasons consume only the four season needs, not more (%.1f)" % year_food)


func test_purchase_priority_and_comfort() -> void:
	var society := make_society(8, true)
	set_all_average(society)
	# Idle household with just enough money for one tunic and no marketable surplus.
	society.assign_job(1, &"")
	society.assign_job(2, &"")
	society.households[1].stock = {"food": 20.0, "wood": 5.0, "stone": 0.0}
	var tunic_price: int = int(society.item_definitions[&"clothing_tunic"].base_price)
	society.treasury.transfer("treasury", "house_1", tunic_price, "test_grant")
	society.process_season("SPRING", 1)
	check(society.treasury.balance("house_1") == 0, "household spends its coins on the top-priority need")
	check(count_items(society, 1, "clothing") == 1, "one tunic bought before any other good")
	check(count_items(society, 1, "furniture") == 0, "no comfort goods while basic clothing is unmet")
	check(society.has_usable_clothing(society.persons[1], &"BODY_CLOTHING") or society.has_usable_clothing(society.persons[2], &"BODY_CLOTHING"), "tunic is worn by a member")
	# Give enough money for full clothing, tools and all comfort fixtures.
	society.treasury.transfer("treasury", "house_1", 15000, "test_grant")
	society.households[1].stock = {"food": 100.0, "wood": 50.0, "stone": 0.0}
	society.process_season("SUMMER", 1)
	check(society.has_usable_clothing(society.persons[1], &"BODY_CLOTHING") and society.has_usable_clothing(society.persons[1], &"FOOTWEAR"), "person 1 fully clothed")
	check(society.has_usable_clothing(society.persons[2], &"BODY_CLOTHING") and society.has_usable_clothing(society.persons[2], &"FOOTWEAR"), "person 2 fully clothed")
	for def_id in [&"furniture_bed", &"furniture_pot", &"furniture_blanket", &"furniture_chest"]:
		check(society.household_has_item(1, def_id), "household owns %s" % def_id)
	check(society.households[1].living_standard == 3, "living standard reaches Comfortable (3) with goods and savings (got %d)" % society.households[1].living_standard)
	# A worker without a tool buys one before comfort goods.
	var society2 := make_society(9, true)
	set_all_average(society2)
	society2.assign_job(1, &"woodcutter")
	society2.assign_job(2, &"")
	society2.households[1].stock = {"food": 20.0, "wood": 5.0, "stone": 0.0}
	society2.treasury.transfer("treasury", "house_1", 3000, "test_grant")
	society2.process_season("SPRING", 1)
	check(society2.has_usable_tool(society2.persons[1], &"tool_axe"), "worker gets the required axe once affordable")


func test_living_standard_tiers() -> void:
	var society := make_society(10, true)
	set_all_average(society)
	var house: HouseholdData = society.households[1]
	check(society.compute_living_standard(house) == 1, "bare household is Subsistence (1)")
	house.stock = {"food": 100.0, "wood": 20.0, "stone": 0.0}
	for person_id in [1, 2]:
		var tunic := society.grant_item(1, &"clothing_tunic")
		society.equip_clothing(person_id, tunic)
		var shoes := society.grant_item(1, &"clothing_shoes")
		society.equip_clothing(person_id, shoes)
	check(society.compute_living_standard(house) == 2, "food, fuel and basic clothing give Basic (2)")
	society.grant_item(1, &"furniture_bed")
	society.grant_item(1, &"furniture_pot")
	society.treasury.transfer("treasury", "house_1", 1000, "test_grant")
	check(society.compute_living_standard(house) == 3, "tools, two fixtures and savings give Comfortable (3)")
	society.grant_item(1, &"furniture_blanket")
	society.grant_item(1, &"furniture_chest")
	for person_id in [1, 2]:
		var cloak := society.grant_item(1, &"clothing_cloak")
		society.equip_clothing(person_id, cloak)
	society.treasury.transfer("treasury", "house_1", 4000, "test_grant")
	check(society.compute_living_standard(house) == 4, "all fixtures, winter clothing and savings give Prosperous (4)")
	house.house_level = 2
	society.treasury.transfer("treasury", "house_1", 15000, "test_grant")
	check(society.compute_living_standard(house) == 5, "large savings and a better house give Wealthy (5)")


func test_satisfaction_from_conditions_not_cash() -> void:
	var society := make_society(11, true)
	set_all_average(society)
	for person in society.persons.values():
		society.assign_job(person.id, &"")
	society.households[1].stock = {"food": 0.0, "wood": 0.0, "stone": 0.0}
	society.households[2].stock = {"food": 100.0, "wood": 20.0, "stone": 0.0}
	society.process_season("SPRING", 1)
	var hungry: HouseholdData = society.households[1]
	var fed: HouseholdData = society.households[2]
	check(hungry.satisfaction < fed.satisfaction,
		"household in hunger is less satisfied than a fed household (%.1f vs %.1f)" % [hungry.satisfaction, fed.satisfaction])


func test_save_load_items_roundtrip() -> void:
	var society := make_society(12, true)
	set_all_average(society)
	assign_table_jobs(society)
	for household in society.households.values():
		society.treasury.transfer("treasury", "house_%d" % household.id, 8000, "test_grant")
	var seasons: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
	for step in 4:
		society.process_season(seasons[step % 4], 1)
	check(society.items.size() > 0, "households bought durable items during the year (%d items)" % society.items.size())
	var json_text := JSON.stringify(society.to_dict())
	var parsed: Variant = JSON.parse_string(json_text)
	var copy := PopulationManager.new()
	copy.setup(999, true)
	copy.from_dict(parsed)
	check(copy.items.size() == society.items.size(), "item instances preserved through JSON save/load")
	var items_ok := true
	for instance_id in society.items:
		if not copy.items.has(instance_id):
			items_ok = false
			continue
		var a: ItemInstance = society.items[instance_id]
		var b: ItemInstance = copy.items[instance_id]
		if a.definition_id != b.definition_id or a.owner_id != b.owner_id or a.custodian_person_id != b.custodian_person_id:
			items_ok = false
		if absf(a.condition - b.condition) > 0.001 or a.equipped_slot != b.equipped_slot:
			items_ok = false
	check(items_ok, "item owner, custody, slot and condition preserved")
	var people_ok := true
	for person in society.persons.values():
		var other: PersonData = copy.persons[person.id]
		if other.clothing_slots != person.clothing_slots or other.tool_instance_id != person.tool_instance_id:
			people_ok = false
	check(people_ok, "clothing slots and held tools preserved")
	check(copy.market.item_stock == society.market.item_stock, "market shelf stock preserved")
	var standards_ok := true
	for household in society.households.values():
		var other: HouseholdData = copy.households[household.id]
		if other.living_standard != household.living_standard:
			standards_ok = false
	check(standards_ok, "living standards preserved")
	var original_summary := society.process_season("SPRING", 2)
	var copy_summary := copy.process_season("SPRING", 2)
	check(int(original_summary["treasury"]) == int(copy_summary["treasury"]), "next season treasury matches after load")
	check(original_summary["household_coins"] == copy_summary["household_coins"], "next season balances match after load")
	check(society.items.size() == copy.items.size(), "item count matches after one more season")


func _init() -> void:
	test_currency_invariants()
	test_market_stock_required()
	test_clothing_slots_and_equip()
	test_tool_assignment_and_efficiency()
	test_transfer_goods()
	test_wear_and_repair()
	test_daily_schedule()
	test_purchase_priority_and_comfort()
	test_living_standard_tiers()
	test_satisfaction_from_conditions_not_cash()
	test_save_load_items_roundtrip()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
