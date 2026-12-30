extends SceneTree
## S4 checks (Society System §6 buyer order): surplus buyers come in order — other families
## first (households short of food or firewood buy from neighbours' surplus above reserve at
## the fixed market price, paid household -> household through the ledger and taxed), then the
## government (building materials for a new house, bought from families first and only the
## remainder from the trader), then the trader within its yearly limits.
## Run: godot --headless --path . --script res://tests/test_s4_buyer_order.gd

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


func make_society(seed_value: int, with_stock: bool = true) -> PopulationManager:
	var society := PopulationManager.new()
	society.setup(seed_value, with_stock)
	for person in society.persons.values():
		person.age = 25
		person.attributes = {
			"strength": 50, "speed": 50, "technical": 50, "intellect": 50, "resilience": 50,
			"literacy": 0, "knowledge": 50, "religiousness": 50,
		}
		person.skills = {}
		person.pregnant = false
	# Clothing and comfort fixtures are already owned, so household purchases after the
	# settlement do not spend the coins these checks follow.
	for household in society.households.values():
		for def_id in [&"furniture_bed", &"furniture_pot", &"furniture_blanket", &"furniture_chest"]:
			society.grant_item(household.id, def_id)
	for person in society.persons.values():
		if not person.alive:
			continue
		for def_id in [&"clothing_tunic", &"clothing_shoes", &"clothing_cloak"]:
			var inst := society.grant_item(person.household_id, def_id)
			society.equip_clothing(person.id, inst)
	return society


func assign_jobs(society: PopulationManager, plan: Array[StringName]) -> void:
	## Assigns the plan and gives every worker the tool of the job, so output is at full rate.
	for index in plan.size():
		var person_id := index + 1
		society.assign_job(person_id, plan[index])
		if plan[index] == &"":
			continue
		var job: JobDefinition = society.jobs[plan[index]]
		if job.required_tool != &"":
			var tool_id := society.grant_item(society.persons[person_id].household_id, job.required_tool)
			society.assign_tool(person_id, tool_id)


func set_stock(society: PopulationManager, food: float, wood: float, stone: float = 0.0) -> void:
	for household in society.households.values():
		household.stock = {"food": food, "wood": wood, "stone": stone}


func ledger_count(society: PopulationManager, reason: String) -> int:
	var count := 0
	for entry in society.treasury.ledger:
		if str(entry["reason"]) == reason:
			count += 1
	return count


func ledger_sum(society: PopulationManager, reason: String) -> int:
	var total := 0
	for entry in society.treasury.ledger:
		if str(entry["reason"]) == reason:
			total += int(entry["amount"])
	return total


func ledger_entry(society: PopulationManager, reason: String) -> Dictionary:
	for index in range(society.treasury.ledger.size() - 1, -1, -1):
		if str(society.treasury.ledger[index]["reason"]) == reason:
			return society.treasury.ledger[index]
	return {}


# ------------------------------------------------------------------ 1. families buy from families first

func test_family_purchase_before_trader() -> void:
	var society := make_society(11)
	# h1 farmer + farmer (60 food in summer), h2 builder + builder (wage, 5 food), h3/h4 farmers.
	assign_jobs(society, [&"farmer", &"farmer", &"builder", &"builder", &"quarryman", &"farmer", &"guard", &"farmer"])
	set_stock(society, 30.0, 6.0)
	society.households[2].stock["food"] = 5.0
	var trader_before := society.treasury.balance("trader")
	var village_before := society.treasury.total_village_coins()
	var summary := society.process_season("SUMMER", 1)
	var h1: HouseholdData = society.households[1]
	var h2: HouseholdData = society.households[2]
	# h2 was short 15 food, earned 50 coins of wages and buys all 15 from h1 (30 food offered).
	check(approx(float(summary["family_purchases"].get("food", 0.0)), 15.0),
		"the short household buys 15 food from another family (%s)" % str(summary["family_purchases"]))
	check(approx(float(summary["purchases"].get("food", 0.0)), 15.0), "the purchase counts toward the food shortfall cover")
	check(approx(float(summary["sales"].get("food", 0.0)), 15.0), "only the remaining 15 food goes to the trader")
	check(approx(float(society.market.trader_bought.get("food", 0.0)), 15.0),
		"the trader bought just the remainder, not the family purchase (%.1f)" % float(society.market.trader_bought.get("food", 0.0)))
	check(approx(float(h2.stock["food"]), 15.0), "the short household ends with the 15 food bought from its neighbour")
	check(approx(float(h1.stock["food"]), 40.0), "the seller keeps its two-season reserve (40 food)")
	# Ledger: household -> household transfer, taxed like any sale.
	var entry := ledger_entry(society, "family_purchase")
	check(not entry.is_empty() and str(entry["from"]) == "house_2" and str(entry["to"]) == "house_1"
		and int(entry["amount"]) == 1500, "money moves house_2 -> house_1 through the ledger (15.00)")
	check(ledger_count(society, "family_purchase") == 1, "one family purchase entry")
	# h1: 15 family + 15 trader = 30 revenue, 10% tax (3.00), food fee 60 x 0.20 = 12.00 -> 15.00 left.
	check(society.treasury.balance("house_1") == 1500,
		"the seller nets 15.00 (30.00 sales, 3.00 tax, 12.00 resource fee) — got %d" % society.treasury.balance("house_1"))
	check(society.treasury.balance("house_2") == 3500, "the buyer keeps 35.00 of its 50.00 wages")
	check(int(summary["tax"]) == ledger_sum(society, "sales_tax"), "sales tax covers family and trader sales")
	# Coins only enter or leave the village through the trader.
	check(society.treasury.total_village_coins() - village_before
		== -(society.treasury.balance("trader") - trader_before),
		"family trade creates no coins (village delta = minus trader delta)")
	check(society.treasury.balance("trader") < trader_before, "the trader still pays for the remainder")
	society.free()


# ------------------------------------------------------------------ 2. family first, trader covers the rest

func test_trader_buys_only_the_remainder() -> void:
	var society := make_society(12)
	assign_jobs(society, [&"farmer", &"builder", &"builder", &"builder", &"quarryman", &"farmer", &"guard", &"farmer"])
	set_stock(society, 40.0, 6.0)
	# h1 (farmer + builder): 40 - 20 ration + 30 harvest = 50, reserve 40 -> offers 10 food.
	# h2 (two builders): no food, 50 coins of wages -> needs 20 food.
	society.households[2].stock["food"] = 0.0
	society.households[3].stock["food"] = 20.0
	society.households[4].stock["food"] = 20.0
	var summary := society.process_season("SUMMER", 1)
	var h1: HouseholdData = society.households[1]
	var h2: HouseholdData = society.households[2]
	check(approx(float(summary["family_purchases"].get("food", 0.0)), 10.0),
		"the neighbour sells its whole 10 food offer to the short family")
	check(approx(float(summary["sales"].get("food", 0.0)), 0.0), "no food is left for the trader")
	check(ledger_count(society, "trader_sell") >= 1 and ledger_sum(society, "trader_sell") == 1000,
		"the trader covers the 10 food the neighbour could not supply (10.00)")
	check(approx(float(summary["purchases"].get("food", 0.0)), 20.0), "the shortfall cover is 10 family + 10 trader")
	check(approx(float(h2.stock["food"]), 20.0), "the short household ends with 20 food")
	check(approx(float(h1.stock["food"]), 40.0), "the seller keeps exactly its reserve")
	check(ledger_count(society, "family_purchase") == 1 and ledger_sum(society, "family_purchase") == 1000,
		"the family purchase moved 10.00")
	# h1: family 10.00 + builder wage 25.00 - tax 1.00 - food fee 6.00 = 28.00.
	check(society.treasury.balance("house_1") == 2800,
		"the seller's income mixes family sale and wage (28.00) — got %d" % society.treasury.balance("house_1"))
	check(society.treasury.balance("house_2") == 3000, "the buyer paid 20.00 of its 50.00 wages (30.00 left)")
	society.free()


# ------------------------------------------------------------------ 3. limited money: partial purchase, no debt

func test_limited_money_partial_purchase() -> void:
	var society := make_society(13)
	assign_jobs(society, [&"farmer", &"farmer", &"", &"", &"quarryman", &"farmer", &"guard", &"farmer"])
	set_stock(society, 30.0, 6.0)
	society.households[2].stock["food"] = 0.0
	check(society.treasury.transfer("treasury", "house_2", 300, "test_grant"), "grant 3.00 to household 2")
	var summary := society.process_season("SUMMER", 1)
	var h2: HouseholdData = society.households[2]
	# h2 is short 20 food, has no job and only 3.00: it buys 3 food from h1 and cannot pay more.
	check(approx(float(summary["family_purchases"].get("food", 0.0)), 3.0),
		"the poor household buys only what it can afford from the family (3 food)")
	check(approx(float(summary["purchases"].get("food", 0.0)), 3.0), "the trader sells nothing without money")
	var poor_trader_spend := 0
	for entry in society.treasury.ledger:
		if str(entry["reason"]) == "trader_sell" and str(entry["from"]) == "house_2":
			poor_trader_spend += int(entry["amount"])
	check(poor_trader_spend == 0, "the trader sells nothing to a buyer without money")
	check(approx(float(h2.stock["food"]), 3.0) and society.treasury.balance("house_2") == 0,
		"the buyer spends its 3.00 and holds 3 food")
	check(ledger_sum(society, "family_purchase") == 300, "the partial family purchase moved 3.00")
	check(h2.satisfaction < 70.0, "the unmet shortfall still costs satisfaction (%.1f)" % h2.satisfaction)
	society.free()


# ------------------------------------------------------------------ 4. government buys building materials from families first

func test_government_buys_from_families_first() -> void:
	var society := make_society(14)
	assign_jobs(society, [&"woodcutter", &"quarryman", &"farmer", &"farmer", &"quarryman", &"farmer", &"builder", &"farmer"])
	set_stock(society, 30.0, 8.0, 0.0)
	society.households[1].stock["wood"] = 60.0
	society.households[1].stock["stone"] = 30.0
	var treasury_before := society.treasury.balance("treasury")
	var trader_before := society.treasury.balance("trader")
	var village_before := society.treasury.total_village_coins()
	var house_id := society.build_new_house()
	check(house_id == 5 and society.households.has(5), "the new house is built (household 5)")
	check(approx(float(society.households[1].stock["wood"]), 20.0)
		and approx(float(society.households[1].stock["stone"]), 10.0),
		"family 1 supplies 40 wood and 20 stone above its reserve")
	check(society.treasury.balance("trader") == trader_before, "the trader sells nothing when families can supply")
	check(ledger_count(society, "house_materials") == 0, "no trader material purchase is recorded")
	check(ledger_count(society, "government_purchase") == 2 and ledger_sum(society, "government_purchase") == 14000,
		"the treasury pays 140.00 to family 1 in two government purchases")
	check(ledger_count(society, "sales_tax") == 2 and ledger_sum(society, "sales_tax") == 1400,
		"the family pays the usual 10% sales tax (14.00)")
	check(society.treasury.balance("treasury") == treasury_before - 14000 + 1400,
		"treasury net cost is 126.00 (140.00 paid, 14.00 tax back)")
	check(society.treasury.balance("house_1") == 12600, "family 1 receives 126.00 net")
	check(society.government_purchase_records.size() == 1, "the purchase is recorded")
	var record: Dictionary = society.government_purchase_records[0]
	check(int(record["household_id"]) == 5 and int(record["cost"]) == 14000 and int(record["tax"]) == 1400,
		"record keeps the new household id, cost and tax")
	check(approx(float(record["from_families"].get("wood", 0.0)), 40.0)
		and approx(float(record["from_families"].get("stone", 0.0)), 20.0)
		and (record["from_trader"] as Dictionary).is_empty(),
		"record lists 40 wood and 20 stone from families, nothing from the trader")
	check(society.treasury.total_village_coins() == village_before,
		"a family-supplied house keeps every coin inside the village")
	# Second house: the family has no surplus left, so the trader supplies everything.
	society.households[1].stock["wood"] = 4.0
	society.households[1].stock["stone"] = 0.0
	for household in society.households.values():
		if household.id != 1 and household.id != 5:
			household.stock["wood"] = 5.0
			household.stock["stone"] = 0.0
	var second_id := society.build_new_house()
	check(second_id == 6, "the second house is built (household 6)")
	var second_record: Dictionary = society.government_purchase_records[1]
	check((second_record["from_families"] as Dictionary).is_empty()
		and approx(float(second_record["from_trader"].get("wood", 0.0)), 40.0)
		and approx(float(second_record["from_trader"].get("stone", 0.0)), 20.0),
		"with no family surplus the trader supplies all 40 wood and 20 stone")
	check(ledger_count(society, "house_materials") == 2 and ledger_sum(society, "house_materials") == 14000,
		"the trader is paid 140.00 (wood 80.00 + stone 60.00)")
	check(int(second_record["tax"]) == 0 and int(second_record["cost"]) == 14000, "the trader purchase costs 140.00, no household tax")
	# Third house: partial family supply, trader covers the rest.
	society.households[1].stock["wood"] = 15.0
	var third_id := society.build_new_house()
	check(third_id == 7, "the third house is built (household 7)")
	var third_record: Dictionary = society.government_purchase_records[2]
	check(approx(float(third_record["from_families"].get("wood", 0.0)), 10.0)
		and approx(float(third_record["from_trader"].get("wood", 0.0)), 30.0)
		and approx(float(third_record["from_trader"].get("stone", 0.0)), 20.0),
		"10 wood come from the family (15 stock - 5 reserve) and 30 wood + 20 stone from the trader")
	check(int(third_record["cost"]) == 14000 and int(third_record["tax"]) == 200,
		"the third purchase still costs 140.00 in total; tax only on the 20.00 family part")
	check(society.treasury.balance("trader") == trader_before + 14000 + 12000,
		"the trader received the trader share of houses 2 and 3 (140.00 + 120.00)")
	society.free()


# ------------------------------------------------------------------ 5. family sale income is taxed and repays recalled loans

func test_family_sales_are_taxed_and_repay_loans() -> void:
	var society := make_society(15)
	assign_jobs(society, [&"farmer", &"farmer", &"builder", &"builder", &"quarryman", &"farmer", &"guard", &"farmer"])
	set_stock(society, 40.0, 6.0)
	society.households[2].stock["food"] = 0.0
	society.households[3].stock["food"] = 20.0
	society.households[4].stock["food"] = 20.0
	check(society.lend_to_household(1, 5000) and society.treasury.transfer("house_1", "house_3", 5000, "test_spend"),
		"family 1 borrows 50.00 and spends it elsewhere")
	check(society.call_in_loan(1) and society.loan_principal(1) == 5000, "family 1 owes a recalled loan of 50.00")
	var summary := society.process_season("SUMMER", 1)
	# h1: 40 - 20 + 60 = 80, reserve 40 -> 40 offered; h2 buys 20 from h1, the trader buys 20.
	check(approx(float(summary["family_purchases"].get("food", 0.0)), 20.0)
		and approx(float(summary["sales"].get("food", 0.0)), 20.0), "h2 buys 20 food from h1; 20 more go to the trader")
	# h1 revenue 40.00: tax 4.00, food fee 12.00 -> balance 24.00 -> half of income (20.00) repays the loan.
	check(int(summary["loan_repayments"]) == 2000, "half of the season income (40.00 -> 20.00) repays the loan")
	check(society.loan_principal(1) == 3000, "the loan principal falls from 50.00 to 30.00")
	check(society.treasury.balance("house_1") == 400, "the seller keeps 4.00 after tax, fee and repayment")
	check(approx(float(society.households[1].stock["food"]), 40.0), "the seller keeps its reserve")
	society.free()


# ------------------------------------------------------------------ 6. determinism and save/load

func normalized(society: PopulationManager) -> String:
	var data: Dictionary = society.to_dict()
	data.erase("current_phase")
	for person in data.get("persons", []):
		(person as Dictionary).erase("current_activity")
	return JSON.stringify(data)


func run_buyer_order_year(society: PopulationManager) -> Array:
	var seasons: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
	var summaries: Array = []
	for step in 4:
		summaries.append(society.process_season(seasons[step], 1))
	return summaries


func test_determinism_and_save_load() -> void:
	var plan: Array[StringName] = [&"farmer", &"farmer", &"builder", &"builder", &"quarryman", &"farmer", &"guard", &"farmer"]
	var first := make_society(16)
	var second := make_society(16)
	for society in [first, second]:
		assign_jobs(society, plan)
		set_stock(society, 30.0, 6.0)
		society.households[2].stock["food"] = 5.0
	var first_summaries := run_buyer_order_year(first)
	var second_summaries := run_buyer_order_year(second)
	check(JSON.stringify(first_summaries) == JSON.stringify(second_summaries),
		"same seed and inputs give the same buyer-order summaries")
	check(normalized(first) == normalized(second), "same seed and inputs give the same village state")
	check(float(first_summaries[1]["family_purchases"].get("food", 0.0)) > 0.0, "the year actually used family purchases")
	# Save/load after two seasons and finish the year: identical to the uninterrupted run.
	var resumed := make_society(16)
	assign_jobs(resumed, plan)
	set_stock(resumed, 30.0, 6.0)
	resumed.households[2].stock["food"] = 5.0
	resumed.process_season("SPRING", 1)
	resumed.process_season("SUMMER", 1)
	var copy := make_society(99, false)
	copy.from_dict(JSON.parse_string(JSON.stringify(resumed.to_dict())))
	copy.process_season("AUTUMN", 1)
	copy.process_season("WINTER", 1)
	check(normalized(copy) == normalized(first), "a saved and reloaded village finishes the year identically")
	check(normalized(copy) == normalized(second), "the reloaded copy matches the second uninterrupted run")
	# Government purchase records survive a round trip.
	var builder := make_society(17)
	assign_jobs(builder, [&"woodcutter", &"quarryman", &"farmer", &"farmer", &"quarryman", &"farmer", &"builder", &"farmer"])
	set_stock(builder, 30.0, 8.0)
	builder.households[1].stock["wood"] = 60.0
	builder.households[1].stock["stone"] = 30.0
	builder.build_new_house()
	var builder_copy := make_society(98, false)
	builder_copy.from_dict(JSON.parse_string(JSON.stringify(builder.to_dict())))
	check(builder_copy.government_purchase_records.size() == 1
		and int(builder_copy.government_purchase_records[0]["cost"]) == 14000
		and approx(float(builder_copy.government_purchase_records[0]["from_families"].get("wood", 0.0)), 40.0),
		"government purchase records survive save/load")
	check(builder_copy.treasury.balance("house_1") == builder.treasury.balance("house_1"),
		"family balances after a government purchase survive save/load")
	var old_data: Dictionary = JSON.parse_string(JSON.stringify(builder.to_dict()))
	old_data.erase("government_purchase_records")
	var old_copy := make_society(97, false)
	old_copy.from_dict(old_data)
	check(old_copy.government_purchase_records.is_empty(), "an older save without purchase records loads cleanly")
	first.free()
	second.free()
	resumed.free()
	copy.free()
	builder.free()
	builder_copy.free()
	old_copy.free()


func _init() -> void:
	test_family_purchase_before_trader()
	test_trader_buys_only_the_remainder()
	test_limited_money_partial_purchase()
	test_government_buys_from_families_first()
	test_family_sales_are_taxed_and_repay_loans()
	test_determinism_and_save_load()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
