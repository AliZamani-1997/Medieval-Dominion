extends SceneTree
## S7 gate checks: the 14 scenarios of Closed Living Economy §23.5 plus the representative-day
## details (ration leaves household stock once at day start, breakfast / packed midday meal /
## evening meal, no double charge at season end, partial ration shortage, spoilage records and
## storage capacity).
## Run: godot --headless --path . --script res://tests/test_household_depth.gd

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


func assign_jobs(society: PopulationManager, plan: Array[StringName]) -> void:
	for index in plan.size():
		society.assign_job(index + 1, plan[index])


# ------------------------------------------------------------------ 1. produce, store, allocate meals, consume once

func test_scenario_01_daily_meals_without_duplication() -> void:
	var society := make_society(1, true)
	set_all_average(society)
	set_stock(society, 40.0, 10.0)
	check(society.begin_season("SPRING", 1), "begin_season starts the representative day")
	check(not society.begin_season("SPRING", 1), "begin_season is idempotent for the same day")
	var stock_ok := true
	for household in society.households.values():
		if not approx(float(household.stock["food"]), 20.0):
			stock_ok = false
	check(stock_ok, "two-adult ration (20 food) leaves household stock once at day start")
	check(approx(society.persons[1].daily_ration, 10.0) and approx(society.persons[2].daily_ration, 10.0),
		"each adult is allocated a 10 unit daily ration")
	society.set_schedule_time(5.0)
	check(approx(society.persons[1].meals_eaten, 4.0), "breakfast eats 40%% of the ration (%.1f)" % society.persons[1].meals_eaten)
	society.set_schedule_time(90.0)
	check(approx(society.persons[1].meals_eaten, 7.0), "midday meal eats another 30%% (%.1f)" % society.persons[1].meals_eaten)
	society.set_schedule_time(150.0)
	check(approx(society.persons[1].meals_eaten, 10.0), "evening meal at home finishes the ration (%.1f)" % society.persons[1].meals_eaten)
	var meals_touch_stock := false
	for household in society.households.values():
		if not approx(float(household.stock["food"]), 20.0):
			meals_touch_stock = true
	check(not meals_touch_stock, "meals never touch household stock again")
	var summary := society.process_season("SPRING", 1)
	check(approx(float(summary["food_eaten"]), 80.0), "settlement counts the ration once for 8 adults (%.1f)" % float(summary["food_eaten"]))
	var no_double := true
	for household in society.households.values():
		if not approx(float(household.stock["food"]), 20.0):
			no_double = false
	check(no_double, "season end does not charge the ration a second time (stock stays 20)")
	check(approx(float(summary["food_spoiled"]), 0.0), "food kept within storage capacity does not spoil")
	society.free()


# ------------------------------------------------------------------ 2. packed food at work

func test_scenario_02_packed_food_at_work() -> void:
	var society := make_society(2, true)
	set_all_average(society)
	set_stock(society, 40.0, 10.0)
	society.assign_job(1, &"woodcutter")
	var worker: PersonData = society.persons[1]
	var homebody: PersonData = society.persons[2]
	check(society.begin_season("SPRING", 1), "day starts with a worker and a stay-at-home partner")
	check(approx(worker.packed_food, 3.0), "worker carries 30%% of the ration as packed food (%.1f)" % worker.packed_food)
	check(approx(homebody.packed_food, 0.0), "non-worker carries no packed food")
	check(approx(float(society.households[1].stock["food"]), 20.0), "packed food left household stock once at day start")
	society.set_schedule_time(5.0)
	check(approx(worker.meals_eaten, 4.0) and approx(worker.packed_food, 3.0),
		"breakfast is eaten at home and the packed food stays carried")
	# Save mid-day, load, and finish the day: the carried food survives the save.
	var copy := make_society(9, true)
	copy.from_dict(JSON.parse_string(JSON.stringify(society.to_dict())))
	var copy_worker: PersonData = copy.persons[1]
	check(approx(copy_worker.packed_food, 3.0) and approx(copy_worker.meals_eaten, 4.0),
		"save/load keeps packed food and eaten meals mid-day")
	check(approx(float(copy.households[1].stock["food"]), 20.0), "save/load keeps the household stock after allocation")
	copy.set_schedule_time(90.0)
	check(approx(copy_worker.packed_food, 0.0) and approx(copy_worker.meals_eaten, 7.0),
		"loaded worker eats the packed midday meal at work")
	society.set_schedule_time(90.0)
	check(approx(worker.packed_food, 0.0) and approx(worker.meals_eaten, 7.0),
		"midday meal eats the packed food at work")
	check(approx(homebody.meals_eaten, 7.0) and approx(homebody.packed_food, 0.0),
		"stay-at-home partner eats the midday meal at home")
	society.set_schedule_time(150.0)
	check(approx(worker.meals_eaten, 10.0) and approx(homebody.meals_eaten, 10.0), "both finish the full ration by evening")
	society.free()
	copy.free()


# ------------------------------------------------------------------ 3. buy clothing from a shop

func test_scenario_03_buy_clothing() -> void:
	var society := make_society(3, true)
	set_all_average(society)
	society.treasury.transfer("treasury", "house_1", 1000, "test_grant")
	var trader_before := society.treasury.balance("trader")
	var stock_before := int(society.market.item_stock["clothing_tunic"])
	var combined_before := society.treasury.total_village_coins() + trader_before
	var price: int = int(society.item_definitions[&"clothing_tunic"].base_price)
	var item_id := society.household_buy_item(1, &"clothing_tunic")
	check(item_id > 0, "household buys a tunic from market stock")
	var inst: ItemInstance = society.items[item_id]
	check(inst.owner_id == 1 and inst.custodian_person_id == -1, "clothing moves to the household store, owned by the household")
	check(society.treasury.balance("house_1") == 1000 - price, "household pays the %d hundredths price" % price)
	check(society.treasury.balance("trader") == trader_before + price, "money moves to the seller (trader)")
	check(int(society.market.item_stock["clothing_tunic"]) == stock_before - 1, "market stock decreases by one")
	var entry: Dictionary = society.treasury.ledger[society.treasury.ledger.size() - 1]
	check(str(entry["reason"]) == "market_purchase", "purchase is recorded in the ledger")
	check(society.treasury.total_village_coins() + society.treasury.balance("trader") == combined_before,
		"village + trader coins stay constant (no money created)")
	society.free()


# ------------------------------------------------------------------ 4. assign clothing to a person, still one owned item

func test_scenario_04_assign_clothing_one_item() -> void:
	var society := make_society(4, true)
	set_all_average(society)
	society.treasury.transfer("treasury", "house_1", 2000, "test_grant")
	var tunic := society.household_buy_item(1, &"clothing_tunic")
	var count_before := society.items.size()
	check(society.equip_clothing(1, tunic), "person 1 wears the tunic")
	var inst: ItemInstance = society.items[tunic]
	check(inst.owner_id == 1 and inst.custodian_person_id == 1 and inst.equipped_slot == &"BODY_CLOTHING",
		"garment stays household-owned with one wearer")
	check(society.persons[1].clothing_slots.get("BODY_CLOTHING", -1) == tunic, "person slot points at the item")
	check(society.items.size() == count_before, "assigning clothing creates no second item")
	check(not society.equip_clothing(2, tunic), "one garment cannot be worn by two people")
	var other := society.household_buy_item(1, &"clothing_tunic")
	check(other > 0 and society.equip_clothing(2, other), "a second tunic can be worn by person 2")
	check(society.items[tunic].custodian_person_id == 1 and society.items[other].custodian_person_id == 2,
		"each garment has its own wearer")
	society.free()


# ------------------------------------------------------------------ 5. tool durability, ownership kept, missing tool effect

func test_scenario_05_tool_durability_and_ownership() -> void:
	var society := make_society(5, true)
	set_all_average(society)
	set_stock(society, 40.0, 10.0)
	society.assign_job(1, &"woodcutter")
	society.assign_job(2, &"woodcutter")
	var axe := society.grant_item(1, &"tool_axe")
	check(axe > 0 and society.assign_tool(1, axe), "worker takes the household-owned axe")
	var inst: ItemInstance = society.items[axe]
	var job: JobDefinition = society.jobs[&"woodcutter"]
	check(approx(society.tool_efficiency(society.persons[1], job), 1.0), "a usable axe gives full efficiency")
	check(approx(society.tool_efficiency(society.persons[2], job), PopulationManager.MISSING_TOOL_EFFICIENCY),
		"a worker without the required tool works at half efficiency")
	var condition_before := inst.condition
	society.process_season("SPRING", 1)
	check(inst.condition < condition_before, "using the axe decreases its durability (%.3f -> %.3f)" % [condition_before, inst.condition])
	check(inst.owner_id == 1 and inst.custodian_person_id == 1, "the axe stays owned by the household and held by the worker")
	var held_by_worker := 0
	for item in society.items.values():
		if item.definition_id == &"tool_axe" and item.custodian_person_id == 1:
			held_by_worker += 1
	check(held_by_worker == 1 and society.items.has(axe), "wear never duplicates the worker's tool (household may buy a second axe for the other worker)")
	society.free()


# ------------------------------------------------------------------ 6. workshop buys inputs, produces, sells to a household

func test_scenario_06_workshop_produces_and_sells() -> void:
	var society := make_society(6, false)
	var military := MilitaryManager.new()
	military.setup(society, 6, false)
	var eq: EquipmentManager = military.equipment
	check(eq.buy_material("wood", 10), "workshop buys 10 wood from the trader")
	check(approx(float(eq.store["wood"]), 10.0), "wood stock rises by exactly 10")
	var job_id := eq.queue_job(&"recipe_weapon_club", &"woodworking")
	check(job_id > 0, "club job queued in the woodworking workshop")
	var job: ProductionJob = eq.jobs[job_id]
	check(approx(float(eq.store["wood"]), 8.0), "job start consumes the 2 wood inputs")
	eq.advance(25.0)
	check(job.status == ProductionJob.COMPLETED, "workshop finishes the club")
	var output: EquipmentInstance = eq.get_instance(job.output_instance_id)
	check(output != null and output.owner_type == "government" and output.item_status == EquipmentInstance.IN_STORAGE,
		"produced club is stored in the government armory")
	var instances_before := eq.instances.size()
	society.treasury.transfer("treasury", "house_1", 1000, "test_grant")
	var treasury_before := society.treasury.balance("treasury")
	var house_before := society.treasury.balance("house_1")
	var trader_before := society.treasury.balance("trader")
	var sale := eq.sell_instance_to_household(output.instance_id, 1)
	check(bool(sale["ok"]) and int(sale["price"]) == 200, "government sells the club to household 1 for 2 coins")
	check(society.treasury.balance("house_1") == house_before - 200 and society.treasury.balance("treasury") == treasury_before + 200,
		"household pays the treasury (internal transfer)")
	check(society.treasury.balance("trader") == trader_before, "internal sale involves no external trader payment")
	check(eq.instances.size() == instances_before, "sale creates no new item")
	check(output.instance_id == job.output_instance_id and output.owner_type == "household" and output.owner_id == 1
		and output.inventory_id == "household_1" and output.item_status == EquipmentInstance.IN_STORAGE,
		"the same club instance changes owner to the household")
	var last: Dictionary = society.treasury.ledger[society.treasury.ledger.size() - 1]
	check(str(last["reason"]) == "equipment_sale", "sale recorded in the ledger")
	check(not bool(eq.sell_instance_to_household(output.instance_id, 1)["ok"]), "the same club cannot be sold twice")
	check(str(eq.sell_instance_to_household(job.output_instance_id, 4)["reason"]) == "item is not in the government store",
		"a sold item is no longer in the government store")
	check(eq.invariant_violations().is_empty(), "equipment invariants hold after the sale")
	military.free()
	society.free()


# ------------------------------------------------------------------ 7. cannot buy without money or stock

func test_scenario_07_no_money_or_no_stock() -> void:
	var society := make_society(7, true)
	set_all_average(society)
	var trader_before := society.treasury.balance("trader")
	var stock_before := int(society.market.item_stock["clothing_tunic"])
	check(society.household_buy_item(2, &"clothing_tunic") == -1, "household without coins cannot buy")
	check(int(society.market.item_stock["clothing_tunic"]) == stock_before
		and society.treasury.balance("trader") == trader_before, "refused purchase leaves stock and balances unchanged")
	society.treasury.transfer("treasury", "house_1", 1000, "test_grant")
	society.market.item_stock["clothing_tunic"] = 0
	check(society.household_buy_item(1, &"clothing_tunic") == -1, "a seller without stock cannot sell")
	check(society.treasury.balance("house_1") == 1000, "refused purchase does not charge the household")
	check(society.household_buy_item(1, &"unknown_item") == -1, "unknown goods cannot be bought")
	society.market.item_stock["clothing_tunic"] = 1
	check(society.household_buy_item(1, &"clothing_tunic") > 0, "with coins and stock the purchase succeeds")
	society.free()


# ------------------------------------------------------------------ 8. market surplus stays unsold when no buyer exists

func test_scenario_08_surplus_stays_unsold() -> void:
	var society := make_society(8, true)
	set_all_average(society)
	var household: HouseholdData = society.households[1]
	household.stock["food"] = 500.0
	society.market.trader_bought["food"] = 200.0    # yearly trader limit already used up
	var sold := society.market.sell_to_trader("house_1", "food", 100.0, society.treasury)
	check(approx(float(sold["units"]), 0.0) and int(sold["revenue"]) == 0, "no buyer: surplus is not sold")
	check(approx(float(household.stock["food"]), 500.0), "unsold surplus stays in household stock")
	check(society.treasury.balance("trader") == 0, "no coins enter without a sale")
	society.market.trader_bought["stone"] = 40.0    # 40 of the 80 stone limit left
	household.stock["stone"] = 100.0
	var stone_sale := society.market.sell_to_trader("house_1", "stone", 100.0, society.treasury)
	check(approx(float(stone_sale["units"]), 40.0) and int(stone_sale["revenue"]) == 12000,
		"only the remaining trader limit (40 stone) is bought")
	var second := society.market.sell_to_trader("house_1", "stone", 60.0, society.treasury)
	check(approx(float(second["units"]), 0.0) and approx(float(household.stock["stone"]), 100.0),
		"an exhausted limit buys nothing more: the remaining stone has no buyer and stays in stock")
	society.free()


# ------------------------------------------------------------------ 9. spoiled food is removed and recorded

func test_scenario_09_spoilage_recorded() -> void:
	var society := make_society(9, true)
	set_all_average(society)
	set_stock(society, 20.0, 10.0)
	society.households[1].stock["food"] = 300.0
	var summary := society.process_season("SPRING", 1)
	# 300 - 20 eaten = 280; reserve 40, trader buys the 200 yearly limit -> 80 left;
	# storage capacity of a level 1 house without chest is 60 -> 20 excess spoils at 10% = 2.
	check(approx(float(society.households[1].stock["food"]), 78.0),
		"food above storage spoils after sales (stock 78, got %.2f)" % float(society.households[1].stock["food"]))
	check(approx(float(summary["food_spoiled"]), 2.0), "settlement reports 2 spoiled food (%.2f)" % float(summary["food_spoiled"]))
	check(society.spoilage_records.size() == 1, "spoilage is recorded as a loss operation")
	if society.spoilage_records.size() == 1:
		var record: Dictionary = society.spoilage_records[0]
		check(int(record["household_id"]) == 1 and str(record["good"]) == "food"
			and approx(float(record["amount"]), 2.0) and str(record["season"]) == "1 SPRING",
			"spoilage record names household, good, amount and season")
	# A storage chest raises the capacity by 20: the same household keeps the 80 without spoilage.
	var with_chest := make_society(10, true)
	set_all_average(with_chest)
	set_stock(with_chest, 20.0, 10.0)
	with_chest.households[1].stock["food"] = 300.0
	with_chest.grant_item(1, &"furniture_chest")
	check(approx(with_chest.food_storage_capacity(with_chest.households[1]), 80.0),
		"storage capacity: base 60 + 20 with a chest (%.1f)" % with_chest.food_storage_capacity(with_chest.households[1]))
	var chest_summary := with_chest.process_season("SPRING", 1)
	check(approx(float(chest_summary["food_spoiled"]), 0.0) and approx(float(with_chest.households[1].stock["food"]), 80.0),
		"a storage chest prevents spoilage of the 80 kept food")
	with_chest.households[1].house_level = 2
	check(approx(with_chest.food_storage_capacity(with_chest.households[1]), 110.0),
		"a level 2 house adds 30 storage (110 with chest)")
	# Spoilage records survive save/load.
	var copy := make_society(11, true)
	copy.from_dict(JSON.parse_string(JSON.stringify(society.to_dict())))
	check(copy.spoilage_records.size() == 1 and approx(float(copy.spoilage_records[0]["amount"]), 2.0),
		"spoilage records survive save/load")
	society.free()
	with_chest.free()
	copy.free()


# ------------------------------------------------------------------ 10. winter fuel shortage lowers satisfaction

func test_scenario_10_winter_fuel_shortage() -> void:
	var society := make_society(11, true)
	set_all_average(society)
	# No guard so no guard bonus; household 1 has no woodcutter and no wood stock.
	assign_jobs(society, [&"builder", &"farmer", &"woodcutter", &"farmer",
		&"quarryman", &"farmer", &"builder", &"farmer"])
	set_stock(society, 100.0, 20.0)
	var cold: HouseholdData = society.households[1]
	cold.stock["wood"] = 0.0
	var summary := society.process_season("WINTER", 1)
	check(approx(float(summary["wood_burned"]), 15.0),
		"three households with wood burn 5 each; the cold one burns nothing (%.1f)" % float(summary["wood_burned"]))
	check(approx(cold.satisfaction, 66.25),
		"household without firewood in winter loses 15 target satisfaction (%.2f)" % cold.satisfaction)
	check(approx(society.households[2].satisfaction, 70.0),
		"household with firewood keeps its satisfaction (%.2f)" % society.households[2].satisfaction)
	check(approx(float(cold.stock["wood"]), 5.0), "after the cold day the household buys 5 firewood from the trader (%.1f)" % float(cold.stock["wood"]))
	society.free()


# ------------------------------------------------------------------ 11. money alone is not a high living standard

func test_scenario_11_rich_household_poor_housing() -> void:
	var society := make_society(12, true)
	set_all_average(society)
	var rich: HouseholdData = society.households[1]
	rich.stock = {"food": 100.0, "wood": 20.0, "stone": 0.0}
	society.treasury.transfer("treasury", "house_1", 50000, "test_grant")
	check(society.compute_living_standard(rich) == 1,
		"500 coins alone leave a bare level 1 house at Subsistence (tier 1)")
	society.assign_job(1, &"woodcutter")
	society.assign_job(2, &"farmer")
	var axe := society.grant_item(1, &"tool_axe")
	var hoe := society.grant_item(1, &"tool_hoe")
	society.assign_tool(1, axe)
	society.assign_tool(2, hoe)
	for person_id in [1, 2]:
		society.equip_clothing(person_id, society.grant_item(1, &"clothing_tunic"))
		society.equip_clothing(person_id, society.grant_item(1, &"clothing_shoes"))
		society.equip_clothing(person_id, society.grant_item(1, &"clothing_cloak"))
	for def_id in [&"furniture_bed", &"furniture_pot", &"furniture_blanket", &"furniture_chest"]:
		society.grant_item(1, def_id)
	check(society.compute_living_standard(rich) == 4,
		"clothing, tools, fixtures and 500 coins still cap a level 1 house at Prosperous (tier 4)")
	rich.house_level = 2
	check(society.compute_living_standard(rich) == 5, "the same goods with a level 2 house reach Wealthy (tier 5)")
	society.free()


# ------------------------------------------------------------------ 12. internal trade keeps total currency constant

func test_scenario_12_internal_trade_keeps_currency() -> void:
	var society := make_society(13, true)
	set_all_average(society)
	assign_jobs(society, [&"woodcutter", &"farmer", &"quarryman", &"farmer",
		&"builder", &"farmer", &"guard", &"farmer"])
	var village_before := society.treasury.total_village_coins()
	var trader_before := society.treasury.balance("trader")
	society.treasury.transfer("treasury", "house_1", 2500, "test_grant")
	check(society.treasury.total_village_coins() == village_before, "an internal grant creates no money")
	society.process_season("SPRING", 1)
	var village_after := society.treasury.total_village_coins()
	var trader_after := society.treasury.balance("trader")
	check(village_after + trader_after == village_before + trader_before,
		"village + trader coins stay constant through the season")
	check(village_after - village_before == trader_before - trader_after,
		"the only change in village coins is what the trader paid")
	society.free()


# ------------------------------------------------------------------ 13. save/load preserves balances and inventories

func test_scenario_13_save_load_preserves_inventory() -> void:
	var society := make_society(14, true)
	set_all_average(society)
	set_stock(society, 40.0, 10.0)
	society.treasury.transfer("treasury", "house_1", 1000, "test_grant")
	society.assign_job(1, &"woodcutter")
	var tunic := society.household_buy_item(1, &"clothing_tunic")
	society.equip_clothing(1, tunic)
	var axe := society.grant_item(1, &"tool_axe")
	society.assign_tool(1, axe)
	society.begin_season("SPRING", 1)
	society.set_schedule_time(5.0)
	var copy := make_society(99, true)
	copy.from_dict(JSON.parse_string(JSON.stringify(society.to_dict())))
	check(copy.treasury.accounts == society.treasury.accounts, "all account balances preserved")
	check(copy.items.size() == society.items.size(), "item count preserved")
	var items_ok := true
	for item_id in society.items:
		var a: ItemInstance = society.items[item_id]
		var b: ItemInstance = copy.items.get(item_id)
		if b == null or b.definition_id != a.definition_id or b.owner_id != a.owner_id \
				or b.custodian_person_id != a.custodian_person_id or b.equipped_slot != a.equipped_slot \
				or absf(b.condition - a.condition) > 0.0001:
			items_ok = false
	check(items_ok, "item ownership, custody, slots and condition preserved")
	var stocks_ok := true
	for household_id in society.households:
		var a: HouseholdData = society.households[household_id]
		var b: HouseholdData = copy.households.get(household_id)
		if b == null or not approx(float(a.stock["food"]), float(b.stock["food"])):
			stocks_ok = false
	check(stocks_ok, "household stock quantities preserved (after the day allocation)")
	var worker: PersonData = copy.persons[1]
	check(approx(worker.packed_food, 3.0) and approx(worker.meals_eaten, 4.0) and approx(worker.daily_ration, 10.0),
		"personal ration, eaten meals and packed food preserved")
	check(worker.clothing_slots.get("BODY_CLOTHING", -1) == tunic and worker.tool_instance_id == axe,
		"worn clothing and held tool preserved")
	check(copy.day_label == society.day_label and approx(float(copy.households[1].stock["food"]), 20.0),
		"the representative day state is restored (no second allocation on load)")
	copy.set_schedule_time(90.0)
	check(approx(worker.packed_food, 0.0) and approx(worker.meals_eaten, 7.0),
		"the loaded day continues: midday packed meal is eaten once")
	society.free()
	copy.free()


# ------------------------------------------------------------------ 14. seasonal reconciliation does not double-charge

func test_scenario_14_no_double_charge() -> void:
	var society := make_society(15, true)
	set_all_average(society)
	set_stock(society, 20.0, 1.0)
	check(society.begin_season("SPRING", 1), "day starts")
	society.set_schedule_time(5.0)
	society.set_schedule_time(90.0)
	society.set_schedule_time(150.0)
	var summary := society.process_season("SPRING", 1)
	check(approx(float(summary["food_eaten"]), 80.0), "first season: food counted once (%.1f)" % float(summary["food_eaten"]))
	check(approx(float(summary["wood_burned"]), 4.0), "first season: fuel counted once (%.1f)" % float(summary["wood_burned"]))
	var empty_ok := true
	for household in society.households.values():
		if not approx(float(household.stock["food"]), 0.0) or not approx(float(household.stock["wood"]), 0.0):
			empty_ok = false
	check(empty_ok, "exact ration and fuel are fully consumed, never charged twice")
	# Second season runs without begin_season (settlement-only path): still charged once.
	set_stock(society, 20.0, 1.0)
	var second := society.process_season("SUMMER", 1)
	check(approx(float(second["food_eaten"]), 80.0) and approx(float(second["wood_burned"]), 4.0),
		"second season without a running day: food and fuel counted once")
	# Third season with the full day path.
	set_stock(society, 20.0, 1.0)
	society.begin_season("AUTUMN", 1)
	society.set_schedule_time(5.0)
	var third := society.process_season("AUTUMN", 1)
	check(approx(float(third["food_eaten"]), 80.0) and approx(float(third["wood_burned"]), 4.0),
		"third season after a partial day: remaining ration finished, total still once")
	var total := float(summary["food_eaten"]) + float(second["food_eaten"]) + float(third["food_eaten"])
	check(approx(total, 240.0), "three seasons consume three rations (240, got %.1f)" % total)
	society.free()


# ------------------------------------------------------------------ partial ration and shortage

func test_partial_ration_and_shortage() -> void:
	var society := make_society(16, true)
	set_all_average(society)
	assign_jobs(society, [&"builder", &"builder", &"woodcutter", &"farmer",
		&"quarryman", &"farmer", &"builder", &"farmer"])
	set_stock(society, 100.0, 10.0)
	var poor: HouseholdData = society.households[1]
	poor.stock["food"] = 10.0
	check(society.begin_season("SPRING", 1), "day starts with a short household")
	check(approx(society.persons[1].daily_ration, 5.0) and approx(society.persons[2].daily_ration, 5.0),
		"a half-full larder gives each adult half the ration (5)")
	check(approx(society.persons[1].packed_food, 1.5), "the working adult packs 30%% of the half ration (1.5)")
	check(approx(float(poor.stock["food"]), 0.0), "the short household gives everything it has")
	society.set_schedule_time(5.0)
	society.set_schedule_time(90.0)
	society.set_schedule_time(150.0)
	check(approx(society.persons[1].meals_eaten, 5.0) and approx(society.persons[1].packed_food, 0.0),
		"the partial ration is eaten by the end of the day")
	var summary := society.process_season("SPRING", 1)
	check(approx(float(poor.satisfaction), 62.5),
		"a food shortage costs 30 target satisfaction (%.2f)" % poor.satisfaction)
	check(approx(float(poor.stock["food"]), 10.0), "after settlement the household buys the 10 missing food (%.1f)" % float(poor.stock["food"]))
	check(approx(float(summary["purchases"].get("food", 0.0)), 10.0), "shortfall purchase recorded (10 food)")
	society.free()


func _init() -> void:
	test_scenario_01_daily_meals_without_duplication()
	test_scenario_02_packed_food_at_work()
	test_scenario_03_buy_clothing()
	test_scenario_04_assign_clothing_one_item()
	test_scenario_05_tool_durability_and_ownership()
	test_scenario_06_workshop_produces_and_sells()
	test_scenario_07_no_money_or_no_stock()
	test_scenario_08_surplus_stays_unsold()
	test_scenario_09_spoilage_recorded()
	test_scenario_10_winter_fuel_shortage()
	test_scenario_11_rich_household_poor_housing()
	test_scenario_12_internal_trade_keeps_currency()
	test_scenario_13_save_load_preserves_inventory()
	test_scenario_14_no_double_charge()
	test_partial_ration_and_shortage()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
