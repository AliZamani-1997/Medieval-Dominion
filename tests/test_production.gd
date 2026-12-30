extends SceneTree
## S8 checks: data-driven civilian workshop recipes (planks, firewood, flour, bread, bricks),
## input purchase, order queueing with single input consumption and single output creation,
## simulation-time progress, trader-limited sales, save/load mid-order, and the S8 gate:
## visible (day-run) and off-screen (settlement-only) households give identical results.
## Run: godot --headless --path . --script res://tests/test_production.gd

const EXPECTED_RECIPES: Dictionary = {
	&"recipe_planks": {"workshop": &"sawmill", "inputs": {"wood": 2.0}, "outputs": {"planks": 1.0}, "duration": 20.0},
	&"recipe_firewood": {"workshop": &"splitter", "inputs": {"wood": 1.0}, "outputs": {"firewood": 2.0}, "duration": 10.0},
	&"recipe_flour": {"workshop": &"mill", "inputs": {"food": 2.0}, "outputs": {"flour": 1.0}, "duration": 20.0},
	&"recipe_bread": {"workshop": &"bakery", "inputs": {"flour": 1.0, "wood": 1.0}, "outputs": {"bread": 2.0}, "duration": 25.0},
	&"recipe_bricks": {"workshop": &"brickworks", "inputs": {"clay": 2.0, "wood": 1.0}, "outputs": {"bricks": 2.0}, "duration": 30.0},
}
const TABLE_PLAN: Array[StringName] = [
	&"woodcutter", &"farmer", &"quarryman", &"farmer",
	&"builder", &"farmer", &"guard", &"farmer",
]
const SEASONS: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]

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


func make_production(society: PopulationManager) -> ProductionManager:
	var production := ProductionManager.new()
	production.setup(society)
	return production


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


func assign_jobs(society: PopulationManager) -> void:
	for index in TABLE_PLAN.size():
		society.assign_job(index + 1, TABLE_PLAN[index])


# ------------------------------------------------------------------ 1. data-driven recipes and market goods

func test_recipes_and_prices() -> void:
	var society := make_society(1, false)
	var production := make_production(society)
	check(production.recipes.size() == 14, "fourteen workshop recipes are loaded (%d)" % production.recipes.size())
	var all_recipes := true
	for recipe_id in EXPECTED_RECIPES:
		if not production.recipes.has(recipe_id):
			all_recipes = false
	check(all_recipes, "recipes for planks, firewood, flour, bread and bricks exist")
	for recipe_id in EXPECTED_RECIPES:
		var expected: Dictionary = EXPECTED_RECIPES[recipe_id]
		var path := "res://resources/production/recipes/%s.tres" % str(recipe_id)
		check(ResourceLoader.exists(path), "recipe resource exists: %s" % path)
		var recipe := load(path) as WorkshopRecipe
		check(recipe != null and recipe.recipe_id == recipe_id and recipe.display_name != "",
			"WorkshopRecipe loads with id and name: %s" % str(recipe_id))
		if recipe == null:
			continue
		check(recipe.workshop_type == expected["workshop"], "%s runs in the %s workshop" % [str(recipe_id), str(expected["workshop"])])
		check(recipe.inputs == expected["inputs"], "%s consumes %s" % [str(recipe_id), str(expected["inputs"])])
		check(recipe.outputs == expected["outputs"], "%s produces %s" % [str(recipe_id), str(expected["outputs"])])
		check(approx(recipe.base_duration, float(expected["duration"])), "%s takes %.0f s" % [str(recipe_id), float(expected["duration"])])
		var recipe_ok := production.recipes.get(recipe_id) != null
		check(recipe_ok, "production manager exposes %s" % str(recipe_id))
	check(production.WORKSHOP_TYPES.size() == 9 and production.workshop_busy(&"sawmill") == false,
		"nine workshops exist and start free")
	# Market carries the raw clay and the processed goods with finite trader limits.
	for good in ["clay", "planks", "firewood", "flour", "bread", "bricks"]:
		check(Market.PRICES.has(good) and int(Market.PRICES[good]) > 0, "market has a price for %s" % good)
		check(Market.TRADER_LIMITS.has(good) and float(Market.TRADER_LIMITS[good]) > 0.0, "trader has a yearly limit for %s" % good)
		check(society.market.trader_bought.has(good), "trader tracks yearly purchases of %s" % good)
	# Value added: each goods recipe's output is worth more than its inputs at market prices.
	# (S10 tool recipes are checked in test_s10_industry.gd against the smelting cost of iron.)
	for recipe_id in production.recipes:
		var recipe: WorkshopRecipe = production.recipes[recipe_id]
		if not Market.PRICES.has(str(recipe.outputs.keys()[0])):
			continue
		var cost := 0.0
		for good in recipe.inputs:
			cost += float(recipe.inputs[good]) * float(Market.PRICES[str(good)])
		var value := 0.0
		for good in recipe.outputs:
			value += float(recipe.outputs[good]) * float(Market.PRICES[str(good)])
		check(value > cost, "%s adds value: inputs %.0f, outputs %.0f hundredths" % [str(recipe_id), cost, value])
	production.free()
	society.free()


# ------------------------------------------------------------------ 2. buy inputs, queue, advance, sell

func test_workshop_flow() -> void:
	var society := make_society(2, false)
	var production := make_production(society)
	var treasury_before := society.treasury.balance("treasury")
	var trader_before := society.treasury.balance("trader")
	var bought := production.buy_input("wood", 4.0)
	check(bool(bought["ok"]) and approx(float(bought["units"]), 4.0) and int(bought["cost"]) == 800,
		"government buys 4 wood from the trader for 8 coins")
	check(approx(float(production.store["wood"]), 4.0), "wood enters the workshop store")
	check(society.treasury.balance("treasury") == treasury_before - 800
		and society.treasury.balance("trader") == trader_before + 800, "treasury pays the trader through the ledger")
	check(str(society.treasury.ledger[-1]["from"]) == "treasury" and str(society.treasury.ledger[-1]["to"]) == "trader",
		"input purchase is logged")
	check(not bool(production.buy_input("planks", 1.0)["ok"]), "processed goods are not raw inputs")
	check(not bool(production.buy_input("gold", 1.0)["ok"]), "unknown goods cannot be bought as inputs")
	check(production.queue_order(&"recipe_bread") == -1, "order refused without its inputs")
	check(approx(float(production.store["wood"]), 4.0), "refused order consumes nothing")
	var order_id := production.queue_order(&"recipe_planks")
	check(order_id == 1 and production.workshop_busy(&"sawmill"), "planks order starts in the sawmill")
	check(approx(float(production.store["wood"]), 2.0), "order start consumes the 2 wood inputs exactly once")
	check(production.queue_order(&"recipe_planks") == -1, "a busy workshop refuses a second order")
	check(production.queue_order(&"recipe_firewood") == 2, "another workshop runs in parallel")
	check(approx(float(production.store["wood"]), 1.0), "firewood order consumes its 1 wood")
	production.advance(0.0)
	var order: Dictionary = production.orders[order_id]
	check(approx(float(order["progress"]), 0.0) and order["status"] == ProductionManager.STATUS_IN_PROGRESS,
		"zero delta (paused) advances nothing")
	production.advance(10.0)
	check(approx(float(order["progress"]), 10.0) and order["status"] == ProductionManager.STATUS_IN_PROGRESS,
		"10 s of simulation time moves the order to 10 s")
	check(not production.store.has("planks") or approx(float(production.store.get("planks", 0.0)), 0.0),
		"no output before the order completes")
	check(production.orders[2]["status"] == ProductionManager.STATUS_COMPLETED and approx(float(production.store["firewood"]), 2.0),
		"10 s firewood order completes: 2 firewood in the store")
	production.advance(10.0)
	check(order["status"] == ProductionManager.STATUS_COMPLETED and approx(float(production.store["planks"]), 1.0),
		"20 s planks order completes: 1 plank in the store")
	check(not production.workshop_busy(&"sawmill"), "sawmill is free again")
	production.advance(100.0)
	check(approx(float(production.store["planks"]), 1.0) and production.production_records.size() == 2,
		"completed orders never produce a second output")
	# Sell outputs to the trader within the yearly limit.
	var treasury_before_sale := society.treasury.balance("treasury")
	var sold := production.sell_output("planks", 1.0)
	check(approx(float(sold["units"]), 1.0) and int(sold["revenue"]) == 600, "trader buys the plank for 6 coins")
	check(society.treasury.balance("treasury") == treasury_before_sale + 600, "sale revenue goes to the treasury")
	check(approx(float(production.store.get("planks", 0.0)), 0.0), "sold plank leaves the store")
	check(approx(float(production.sell_output("planks", 1.0)["units"]), 0.0), "cannot sell goods the store does not own")
	# Trader yearly limit caps what the village can sell.
	production.store["bricks"] = 70.0
	var bricks_sold := production.sell_output("bricks", 70.0)
	check(approx(float(bricks_sold["units"]), float(Market.TRADER_LIMITS["bricks"])),
		"trader buys only its yearly limit of bricks (%d)" % int(float(Market.TRADER_LIMITS["bricks"])))
	check(approx(float(production.store["bricks"]), 70.0 - float(Market.TRADER_LIMITS["bricks"])),
		"bricks above the trader limit stay in the store")
	check(approx(float(production.sell_output("bricks", 20.0)["units"]), 0.0), "an exhausted limit buys nothing more")
	check(production.invariant_violations().is_empty(), "workshop invariants hold")
	production.free()
	society.free()


# ------------------------------------------------------------------ 3. buy missing inputs for one run

func test_buy_inputs_for_recipe() -> void:
	var society := make_society(3, false)
	var production := make_production(society)
	var treasury_before := society.treasury.balance("treasury")
	var spent := production.buy_inputs_for(&"recipe_bricks")
	# bricks: 2 clay (1 each) + 1 wood (2) = 4 coins = 400 hundredths
	check(spent == 400 and society.treasury.balance("treasury") == treasury_before - 400,
		"buying inputs for bricks costs 4 coins (%d hundredths)" % spent)
	check(approx(float(production.store["clay"]), 2.0) and approx(float(production.store["wood"]), 1.0),
		"clay and wood arrive in the store")
	check(production.buy_inputs_for(&"recipe_bricks") == 0, "inputs already in the store are not bought twice")
	var order_id := production.queue_order(&"recipe_bricks")
	check(order_id > 0 and production.workshop_busy(&"brickworks"), "bricks order starts")
	check(production.buy_inputs_for(&"recipe_bricks") == 400, "after the order consumed its inputs, a second run buys them again")
	production.advance(30.0)
	check(approx(float(production.store.get("bricks", 0.0)), 2.0), "30 s brickworks order yields 2 bricks")
	check(approx(float(production.store.get("clay", 0.0)), 2.0) and approx(float(production.store.get("wood", 0.0)), 1.0),
		"inputs for the second run are in the store")
	production.free()
	society.free()


# ------------------------------------------------------------------ 4. save/load mid-order

func test_save_load_mid_order() -> void:
	var society := make_society(4, false)
	var production := make_production(society)
	# Mill flour first (bread needs flour), then start a bread order and save mid-order.
	production.buy_input("food", 2.0)
	var flour_order := production.queue_order(&"recipe_flour")
	production.advance(20.0)
	check(production.orders[flour_order]["status"] == ProductionManager.STATUS_COMPLETED
		and approx(float(production.store.get("flour", 0.0)), 1.0), "mill turns 2 food into 1 flour")
	production.buy_input("wood", 1.0)
	var order_id := production.queue_order(&"recipe_bread")
	production.advance(10.0)
	check(order_id > 0 and approx(float(production.store.get("wood", 0.0)), 0.0), "bread order consumed flour and wood")
	var copy_society := make_society(9, false)
	copy_society.from_dict(JSON.parse_string(JSON.stringify(society.to_dict())))
	var copy := make_production(copy_society)
	copy.from_dict(JSON.parse_string(JSON.stringify(production.to_dict())))
	check(approx(float(copy.store.get("flour", 0.0)), float(production.store.get("flour", 0.0)))
		and approx(float(copy.store.get("wood", 0.0)), float(production.store.get("wood", 0.0))),
		"store stock survives save/load")
	check(copy.workshop_busy(&"bakery") and approx(float(copy.orders[order_id]["progress"]), 10.0),
		"running order and its progress survive save/load")
	copy.advance(14.0)
	check(copy.orders[order_id]["status"] == ProductionManager.STATUS_IN_PROGRESS, "14 s more is not enough (25 s order)")
	copy.advance(1.0)
	check(copy.orders[order_id]["status"] == ProductionManager.STATUS_COMPLETED
		and approx(float(copy.store.get("bread", 0.0)), 2.0), "loaded order completes once with 2 bread")
	copy.advance(50.0)
	check(approx(float(copy.store.get("bread", 0.0)), 2.0) and copy.production_records.size() == 2,
		"loaded completed order never produces again (2 records: flour and bread)")
	check(copy.invariant_violations().is_empty(), "invariants hold after load")
	copy.free()
	copy_society.free()
	production.free()
	society.free()


# ------------------------------------------------------------------ 5. S8 gate: visible and off-screen households match

func run_seasons(society: PopulationManager, seasons_count: int, near: bool) -> Array:
	## near = the representative day runs (ration allocated at day start, meals served);
	## far = only the season settlement runs (off-screen household).
	var summaries: Array = []
	for step in seasons_count:
		var season: String = SEASONS[step % 4]
		var year := 1 + step / 4
		if near:
			society.begin_season(season, year)
			society.set_schedule_time(5.0)
			society.set_schedule_time(90.0)
			society.set_schedule_time(150.0)
		summaries.append(society.process_season(season, year))
	return summaries


func normalized(society: PopulationManager) -> Dictionary:
	## Drops presentation-only fields (the running day clock and each person's visual activity)
	## so only simulation state is compared.
	var data: Dictionary = society.to_dict()
	data.erase("current_phase")
	var persons: Array = data.get("persons", [])
	for person in persons:
		(person as Dictionary).erase("current_activity")
	return data


func test_visible_and_offscreen_households_match() -> void:
	var near := make_society(31, true)
	var far := make_society(31, true)
	for society in [near, far]:
		set_all_average(society)
		assign_jobs(society)
		for household in society.households.values():
			household.stock = {"food": 60.0, "wood": 12.0, "stone": 0.0}
	var near_summaries := run_seasons(near, 8, true)
	var far_summaries := run_seasons(far, 8, false)
	var food_ok := true
	var wood_ok := true
	for step in near_summaries.size():
		if not approx(float(near_summaries[step]["food_eaten"]), float(far_summaries[step]["food_eaten"])):
			food_ok = false
		if not approx(float(near_summaries[step]["wood_burned"]), float(far_summaries[step]["wood_burned"])):
			wood_ok = false
	check(food_ok, "each season eats the same food in both modes")
	check(wood_ok, "each season burns the same firewood in both modes")
	check(JSON.stringify(normalized(near)) == JSON.stringify(normalized(far)),
		"after 8 seasons the day-run and off-screen villages are identical (stock, coins, satisfaction, people)")
	# Short-stock season: the ration leaves stock before the day's harvest in both modes.
	var poor_near := make_society(32, true)
	var poor_far := make_society(32, true)
	for society in [poor_near, poor_far]:
		set_all_average(society)
		society.assign_job(2, &"farmer")
		society.households[1].stock = {"food": 5.0, "wood": 10.0, "stone": 0.0}
		society.households[2].stock = {"food": 40.0, "wood": 10.0, "stone": 0.0}
		society.households[3].stock = {"food": 40.0, "wood": 10.0, "stone": 0.0}
		society.households[4].stock = {"food": 40.0, "wood": 10.0, "stone": 0.0}
	var poor_near_summary: Dictionary = run_seasons(poor_near, 1, true)[0]
	var poor_far_summary: Dictionary = run_seasons(poor_far, 1, false)[0]
	check(approx(float(poor_near_summary["food_eaten"]), float(poor_far_summary["food_eaten"])),
		"short household eats the same food in both modes (%.1f)" % float(poor_near_summary["food_eaten"]))
	check(approx(float(poor_near.households[1].satisfaction), float(poor_far.households[1].satisfaction)),
		"short household ends with the same satisfaction in both modes (%.2f)" % float(poor_near.households[1].satisfaction))
	check(poor_near.households[1].satisfaction < 70.0,
		"the shortage lowers satisfaction in both modes (%.2f)" % poor_near.households[1].satisfaction)
	check(JSON.stringify(normalized(poor_near)) == JSON.stringify(normalized(poor_far)),
		"the short-stock village is identical after one season in both modes")
	# Mixed village: some households run the day, others are settled off-screen.
	var mixed := make_society(31, true)
	set_all_average(mixed)
	assign_jobs(mixed)
	for household in mixed.households.values():
		household.stock = {"food": 60.0, "wood": 12.0, "stone": 0.0}
	for step in 8:
		var season: String = SEASONS[step % 4]
		var year := 1 + step / 4
		mixed.begin_season(season, year)
		mixed.set_schedule_time(5.0)
		mixed.set_schedule_time(90.0)
		mixed.set_schedule_time(150.0)
		mixed.process_season(season, year)
	check(JSON.stringify(normalized(mixed)) == JSON.stringify(normalized(far)),
		"a village where the day runs everywhere matches the off-screen settlement exactly")
	near.free()
	far.free()
	poor_near.free()
	poor_far.free()
	mixed.free()


# ------------------------------------------------------------------ 6. workshop panel

func rows_with_meta(node: Node, key: String, out: Array) -> void:
	for child in node.get_children():
		if child.has_meta(key):
			out.append(child)
		rows_with_meta(child, key, out)


func test_panel_flow() -> void:
	var society := make_society(6, false)
	var production := make_production(society)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var panel := ProductionPanel.new()
	layer.add_child(panel)
	panel.setup(production)
	await process_frame
	var rows: Array = []
	rows_with_meta(panel, "recipe_id", rows)
	check(rows.size() == 14, "workshop panel lists all fourteen recipes (%d rows)" % rows.size())
	var bricks_row: Node = null
	for row in rows:
		if str(row.get_meta("recipe_id")) == "recipe_bricks":
			bricks_row = row
	check(bricks_row != null, "bricks recipe row exists")
	if bricks_row != null:
		var buy := bricks_row.find_child("BuyButton", true, false) as Button
		var start := bricks_row.find_child("StartButton", true, false) as Button
		var sell := bricks_row.find_child("SellButton", true, false) as Button
		var status := bricks_row.find_child("RecipeStatus", true, false) as Label
		check(buy != null and start != null and sell != null and status != null,
			"recipe row has buy, start, sell buttons and a status label")
		check(start.disabled, "start is disabled before the inputs are in the store")
		buy.pressed.emit()
		check(approx(float(production.store.get("clay", 0.0)), 2.0) and approx(float(production.store.get("wood", 0.0)), 1.0),
			"Buy button buys the missing inputs for one run")
		check(not start.disabled, "start is enabled once the inputs are stored")
		start.pressed.emit()
		check(production.workshop_busy(&"brickworks"), "Start button queues the order")
		production.advance(15.0)
		panel.refresh()
		check(status.text == "50%", "status label shows order progress (%s)" % status.text)
		production.advance(15.0)
		panel.refresh()
		check(status.text == "idle" and not sell.disabled, "completed order returns to idle and enables Sell")
		sell.pressed.emit()
		check(approx(float(production.store.get("bricks", 0.0)), 0.0), "Sell button sells the stored output to the trader")
		check(society.treasury.balance("treasury") == PopulationManager.START_TREASURY - 400 + 800
			and society.treasury.balance("trader") == 400 - 800,
			"treasury nets +4 coins (paid 4, earned 8); trader pays 8 for the bricks (trader %d)" % society.treasury.balance("trader"))
	panel.queue_free()
	layer.queue_free()
	production.free()
	society.free()
	await process_frame


func _init() -> void:
	test_recipes_and_prices()
	test_workshop_flow()
	test_buy_inputs_for_recipe()
	test_save_load_mid_order()
	test_visible_and_offscreen_households_match()
	await test_panel_flow()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
