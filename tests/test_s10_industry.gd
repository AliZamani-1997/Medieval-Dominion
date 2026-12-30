extends SceneTree
## S10 checks: industry chains — iron and copper smelting, leather tanning, cloth and linen
## weaving, forged tools — with inputs consumed exactly once and outputs created exactly once,
## trader-limited sales, forged tools restocking the market shelf, delivery of processed
## materials to the military armoury store, save/load mid-order and the workshop panel.
## Run: godot --headless --path . --script res://tests/test_s10_industry.gd

const EXPECTED_RECIPES: Dictionary = {
	&"recipe_iron": {"workshop": &"smelter", "inputs": {"iron_ore": 2.0, "coal": 1.0}, "outputs": {"iron": 2.0}, "duration": 30.0},
	&"recipe_copper": {"workshop": &"smelter", "inputs": {"copper_ore": 2.0, "coal": 1.0}, "outputs": {"copper": 2.0}, "duration": 30.0},
	&"recipe_leather": {"workshop": &"tannery", "inputs": {"raw_hide": 3.0}, "outputs": {"leather": 2.0}, "duration": 25.0},
	&"recipe_cloth": {"workshop": &"weaver", "inputs": {"raw_wool": 2.0}, "outputs": {"cloth": 1.0}, "duration": 20.0},
	&"recipe_linen": {"workshop": &"weaver", "inputs": {"flax": 2.0}, "outputs": {"linen": 1.0}, "duration": 20.0},
	&"recipe_tool_axe": {"workshop": &"blacksmith", "inputs": {"iron": 1.0, "wood": 1.0}, "outputs": {"tool_axe": 1.0}, "duration": 25.0},
	&"recipe_tool_pickaxe": {"workshop": &"blacksmith", "inputs": {"iron": 1.0, "wood": 1.0}, "outputs": {"tool_pickaxe": 1.0}, "duration": 25.0},
	&"recipe_tool_hoe": {"workshop": &"blacksmith", "inputs": {"iron": 1.0, "wood": 1.0}, "outputs": {"tool_hoe": 1.0}, "duration": 20.0},
	&"recipe_tool_hammer": {"workshop": &"blacksmith", "inputs": {"iron": 1.0, "wood": 1.0}, "outputs": {"tool_hammer": 1.0}, "duration": 20.0},
}
const EXPECTED_PRICES: Dictionary = {
	"iron_ore": 200, "copper_ore": 200, "coal": 100, "raw_hide": 100, "raw_wool": 100, "flax": 100,
	"iron": 500, "copper": 500, "leather": 250, "cloth": 300, "linen": 350,
}
const EXPECTED_LIMITS: Dictionary = {
	"iron_ore": 60.0, "copper_ore": 40.0, "coal": 80.0, "raw_hide": 60.0, "raw_wool": 60.0, "flax": 40.0,
	"iron": 50.0, "copper": 30.0, "leather": 50.0, "cloth": 40.0, "linen": 40.0,
	"tool_axe": 20.0, "tool_pickaxe": 20.0, "tool_hoe": 20.0, "tool_hammer": 20.0,
}
const TOOL_PRICES: Dictionary = {"tool_axe": 700, "tool_pickaxe": 700, "tool_hoe": 600, "tool_hammer": 650}
const RAW_INDUSTRY_GOODS: Array[String] = ["iron_ore", "copper_ore", "coal", "raw_hide", "raw_wool", "flax"]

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


func make_society(seed_value: int) -> PopulationManager:
	var society := PopulationManager.new()
	society.setup(seed_value, false)
	return society


func make_production(society: PopulationManager) -> ProductionManager:
	var production := ProductionManager.new()
	production.setup(society)
	return production


func make_world(seed_value: int) -> Dictionary:
	var society := make_society(seed_value)
	var production := make_production(society)
	var military := MilitaryManager.new()
	military.setup(society, seed_value, true)
	production.equipment = military.equipment
	return {"society": society, "production": production, "military": military,
		"equipment": military.equipment}


func free_world(world: Dictionary) -> void:
	(world["production"] as ProductionManager).free()
	(world["society"] as PopulationManager).free()
	(world["military"] as MilitaryManager).free()


# ------------------------------------------------------------------ 1. data: recipes, prices, limits, icons

func test_recipes_and_market() -> void:
	var society := make_society(1)
	var production := make_production(society)
	check(production.recipes.size() == 14, "fourteen workshop recipes are loaded (%d)" % production.recipes.size())
	var all_recipes := true
	for recipe_id in EXPECTED_RECIPES:
		if not production.recipes.has(recipe_id):
			all_recipes = false
	check(all_recipes, "recipes for iron, copper, leather, cloth, linen and four tools exist")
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
	for workshop in [&"smelter", &"tannery", &"weaver", &"blacksmith"]:
		check(production.WORKSHOP_TYPES.has(workshop) and not production.workshop_busy(workshop),
			"workshop %s exists and starts free" % str(workshop))
	check(production.WORKSHOP_TYPES.size() == 9, "nine workshop types exist (%d)" % production.WORKSHOP_TYPES.size())
	var ids := production.recipe_ids()
	check(ids.size() == 14 and ids[0] == &"recipe_planks" and ids[4] == &"recipe_bricks"
		and ids[5] == &"recipe_copper" and ids[6] == &"recipe_iron" and ids[7] == &"recipe_leather"
		and ids[8] == &"recipe_cloth" and ids[9] == &"recipe_linen" and ids[13] == &"recipe_tool_pickaxe",
		"recipes list in workshop progression order (S8 workshops first, then industry)")
	for good in RAW_INDUSTRY_GOODS:
		check(production.RAW_INPUTS.has(good), "%s is a raw input the trader sells" % good)
	# Market prices, trader limits and yearly counters.
	for good in EXPECTED_PRICES:
		check(int(Market.PRICES.get(good, -1)) == int(EXPECTED_PRICES[good]),
			"market price of %s is %d hundredths" % [good, int(EXPECTED_PRICES[good])])
	for good in EXPECTED_LIMITS:
		check(approx(float(Market.TRADER_LIMITS.get(good, -1.0)), float(EXPECTED_LIMITS[good])),
			"trader yearly limit of %s is %.0f" % [good, float(EXPECTED_LIMITS[good])])
		check(society.market.trader_bought.has(good) and approx(float(society.market.trader_bought[good]), 0.0),
			"trader tracks yearly purchases of %s from zero" % good)
	check(society.market.trader_bought.size() == Market.TRADER_LIMITS.size(),
		"every trader limit has a yearly counter (%d)" % society.market.trader_bought.size())
	# Processed materials are sold to the armoury at the same price the trader charges for them.
	for good in ["iron", "leather", "cloth"]:
		check(int(Market.PRICES[good]) == int(EquipmentManager.MATERIAL_PRICES[good]),
			"%s price matches the armoury material price (%d)" % [good, int(Market.PRICES[good])])
	# Value added at market prices for the material chains.
	for recipe_id in [&"recipe_iron", &"recipe_copper", &"recipe_leather", &"recipe_cloth", &"recipe_linen"]:
		var recipe: WorkshopRecipe = production.recipes[recipe_id]
		var cost := 0.0
		for good in recipe.inputs:
			cost += float(recipe.inputs[good]) * float(Market.PRICES[str(good)])
		var value := 0.0
		for good in recipe.outputs:
			value += float(recipe.outputs[good]) * float(Market.PRICES[str(good)])
		check(value > cost, "%s adds value: inputs %.0f, outputs %.0f hundredths" % [str(recipe_id), cost, value])
	# Tool recipes cost 1 smelted iron (2 iron_ore + 1 coal -> 2 iron = 250 each) + 1 wood = 450
	# and sell at the tool's base price, so the chain profits even when market iron is 500.
	var smelted_iron_cost := (2.0 * float(Market.PRICES["iron_ore"]) + float(Market.PRICES["coal"])) / 2.0
	check(approx(smelted_iron_cost, 250.0), "one smelted iron costs 2.50 in raw inputs (%.0f)" % smelted_iron_cost)
	for tool_id in TOOL_PRICES:
		check(float(TOOL_PRICES[tool_id]) > smelted_iron_cost + float(Market.PRICES["wood"]),
			"%s sells above its chain cost (%.0f > %.0f)" % [tool_id, float(TOOL_PRICES[tool_id]), smelted_iron_cost + float(Market.PRICES["wood"])])
		check(production.is_tool_good(tool_id) and not Market.PRICES.has(tool_id),
			"%s is a durable tool, not a bulk good" % tool_id)
		check(society.item_definitions.has(StringName(tool_id))
			and int((society.item_definitions[StringName(tool_id)] as ItemDefinition).base_price) == int(TOOL_PRICES[tool_id]),
			"%s base price is %d hundredths" % [tool_id, int(TOOL_PRICES[tool_id])])
	check(not production.is_tool_good("iron") and not production.is_tool_good("planks"), "goods are not tools")
	# Every new good has a full-colour item icon; tools use their item icons.
	for good in EXPECTED_PRICES:
		var slug := ItemIconCatalog.slug_for(StringName(good), "good")
		check(slug != "" and ResourceLoader.exists("res://icons/items/%s.svg" % slug),
			"%s has an item icon (%s)" % [good, slug])
	for tool_id in TOOL_PRICES:
		var tool_slug := ItemIconCatalog.slug_for(StringName(tool_id), "item")
		check(tool_slug != "" and ResourceLoader.exists("res://icons/items/%s.svg" % tool_slug),
			"%s has a tool icon (%s)" % [tool_id, tool_slug])
	production.free()
	society.free()


# ------------------------------------------------------------------ 2. iron and copper chains

func test_iron_and_copper_chains() -> void:
	var society := make_society(2)
	var production := make_production(society)
	var start := society.treasury.balance("treasury")
	# Raw ore and coal are bought from the trader; processed iron cannot be bought as a raw input.
	var ore := production.buy_input("iron_ore", 2.0)
	var coal := production.buy_input("coal", 1.0)
	check(bool(ore["ok"]) and int(ore["cost"]) == 400, "2 iron ore cost 4.00 from the trader")
	check(bool(coal["ok"]) and int(coal["cost"]) == 100, "1 coal costs 1.00 from the trader")
	check(society.treasury.balance("treasury") == start - 500, "treasury paid 5.00 for one smelting run")
	check(approx(float(production.store["iron_ore"]), 2.0) and approx(float(production.store["coal"]), 1.0),
		"ore and coal enter the workshop store")
	var refused := production.buy_input("iron", 1.0)
	check(not bool(refused["ok"]) and not production.store.has("iron"), "processed iron is not a raw input")
	check(production.buy_input("copper", 1.0)["ok"] == false, "processed copper is not a raw input")
	check(production.raw_input_cost(&"recipe_iron") == 500, "raw input cost of one iron run is 5.00")
	# Queue the smelter: inputs are consumed once on start.
	var order_id := production.queue_order(&"recipe_iron")
	check(order_id == 1 and production.workshop_busy(&"smelter"), "iron order starts in the smelter")
	check(approx(float(production.store.get("iron_ore", 0.0)), 0.0)
		and approx(float(production.store.get("coal", 0.0)), 0.0), "the smelter consumes 2 ore and 1 coal once")
	check(production.queue_order(&"recipe_iron") == -1, "the busy smelter refuses a second iron order")
	check(production.queue_order(&"recipe_copper") == -1, "the busy smelter refuses a copper order too")
	check(approx(float(production.store.get("iron", 0.0)), 0.0), "no iron exists before the order completes")
	production.advance(29.9)
	check(production.orders[order_id]["status"] == ProductionManager.STATUS_IN_PROGRESS
		and approx(float(production.store.get("iron", 0.0)), 0.0), "29.9 s leaves the iron order running")
	production.advance(0.1)
	check(production.orders[order_id]["status"] == ProductionManager.STATUS_COMPLETED
		and approx(float(production.store.get("iron", 0.0)), 2.0), "30 s completes the order with exactly 2 iron")
	check(not production.workshop_busy(&"smelter"), "smelter is free again")
	production.advance(100.0)
	check(approx(float(production.store.get("iron", 0.0)), 2.0) and production.production_records.size() == 1,
		"a completed order never produces iron twice")
	check(production.invariant_violations().is_empty(), "workshop invariants hold after smelting")
	# Sell the iron ingots to the trader at 5.00 each.
	var sold := production.sell_output("iron", 2.0)
	check(approx(float(sold["units"]), 2.0) and int(sold["revenue"]) == 1000, "trader buys 2 iron for 10.00")
	check(society.treasury.balance("treasury") == start - 500 + 1000, "the iron chain nets +5.00 for the treasury")
	check(approx(float(production.store.get("iron", 0.0)), 0.0), "sold iron leaves the store")
	check(str(society.treasury.ledger[-1]["reason"]) == "trader_buy"
		and str(society.treasury.ledger[-1]["from"]) == "trader", "iron sale is logged through the ledger")
	# Copper chain in the same smelter.
	var copper_ore := production.buy_input("copper_ore", 2.0)
	var coal2 := production.buy_input("coal", 1.0)
	check(bool(copper_ore["ok"]) and bool(coal2["ok"]), "copper ore and coal are bought")
	var copper_order := production.queue_order(&"recipe_copper")
	check(copper_order > 0 and production.workshop_busy(&"smelter"), "copper order starts once the smelter is free")
	check(approx(float(production.store.get("copper_ore", 0.0)), 0.0), "the smelter consumes its copper ore")
	production.advance(30.0)
	check(production.orders[copper_order]["status"] == ProductionManager.STATUS_COMPLETED
		and approx(float(production.store.get("copper", 0.0)), 2.0), "30 s yields exactly 2 copper")
	var copper_sold := production.sell_output("copper", 2.0)
	check(approx(float(copper_sold["units"]), 2.0) and int(copper_sold["revenue"]) == 1000,
		"trader buys 2 copper for 10.00")
	check(approx(float(production.store.get("copper", 0.0)), 0.0), "sold copper leaves the store")
	# Yearly limit caps iron sales; unsold iron stays in the store. The 2 iron sold above already
	# used 2 of the 50-unit yearly limit, so 48 remain this year.
	production.store["iron"] = 60.0
	var remaining_iron := society.market.trader_remaining("iron")
	check(approx(remaining_iron, 48.0), "48 of the 50 iron limit remain after the earlier sale")
	var capped := production.sell_output("iron", 60.0)
	check(approx(float(capped["units"]), remaining_iron) and int(capped["revenue"]) == roundi(remaining_iron) * 500,
		"trader buys only its remaining yearly limit of iron (%.0f)" % remaining_iron)
	check(approx(float(production.store["iron"]), 60.0 - remaining_iron), "iron above the limit stays in the store")
	check(approx(float(production.sell_output("iron", 10.0)["units"]), 0.0), "an exhausted iron limit buys nothing more")
	check(production.invariant_violations().is_empty(), "workshop invariants hold at the end")
	production.free()
	society.free()


# ------------------------------------------------------------------ 3. leather, cloth and linen

func test_leather_and_textiles() -> void:
	var society := make_society(3)
	var production := make_production(society)
	var start := society.treasury.balance("treasury")
	# Tannery: 3 raw hide -> 2 leather in 25 s.
	var spent_hide := production.buy_inputs_for(&"recipe_leather")
	check(spent_hide == 300 and society.treasury.balance("treasury") == start - 300,
		"buying inputs for leather costs 3.00 (%d hundredths)" % spent_hide)
	check(approx(float(production.store.get("raw_hide", 0.0)), 3.0), "3 raw hides arrive in the store")
	check(production.raw_input_cost(&"recipe_leather") == 300, "raw input cost of one leather run is 3.00")
	var leather_order := production.queue_order(&"recipe_leather")
	check(leather_order > 0 and production.workshop_busy(&"tannery"), "leather order starts in the tannery")
	check(approx(float(production.store.get("raw_hide", 0.0)), 0.0), "the tannery consumes its 3 hides once")
	production.advance(24.9)
	check(approx(float(production.store.get("leather", 0.0)), 0.0), "no leather before 25 s")
	production.advance(0.1)
	check(production.orders[leather_order]["status"] == ProductionManager.STATUS_COMPLETED
		and approx(float(production.store.get("leather", 0.0)), 2.0), "25 s yields exactly 2 leather")
	production.advance(50.0)
	check(approx(float(production.store.get("leather", 0.0)), 2.0), "the leather order never produces twice")
	var leather_sold := production.sell_output("leather", 2.0)
	check(approx(float(leather_sold["units"]), 2.0) and int(leather_sold["revenue"]) == 500,
		"trader buys 2 leather for 5.00")
	check(not production.store_has("leather", 0.1), "sold leather leaves the store")
	# Weaver: 2 raw wool -> 1 cloth in 20 s, then 2 flax -> 1 linen in 20 s.
	var spent_wool := production.buy_inputs_for(&"recipe_cloth")
	check(spent_wool == 200, "buying inputs for cloth costs 2.00 (%d hundredths)" % spent_wool)
	var cloth_order := production.queue_order(&"recipe_cloth")
	check(cloth_order > 0 and production.workshop_busy(&"weaver"), "cloth order starts in the weaver")
	production.advance(20.0)
	check(production.orders[cloth_order]["status"] == ProductionManager.STATUS_COMPLETED
		and approx(float(production.store.get("cloth", 0.0)), 1.0), "20 s yields exactly 1 cloth")
	var spent_flax := production.buy_inputs_for(&"recipe_linen")
	check(spent_flax == 200, "buying inputs for linen costs 2.00 (%d hundredths)" % spent_flax)
	var linen_order := production.queue_order(&"recipe_linen")
	check(linen_order > 0 and production.workshop_busy(&"weaver"), "linen order starts once the weaver is free")
	check(production.queue_order(&"recipe_cloth") == -1, "the busy weaver refuses a second textile order")
	production.advance(20.0)
	check(production.orders[linen_order]["status"] == ProductionManager.STATUS_COMPLETED
		and approx(float(production.store.get("linen", 0.0)), 1.0), "20 s yields exactly 1 linen")
	var cloth_sold := production.sell_output("cloth", 1.0)
	check(approx(float(cloth_sold["units"]), 1.0) and int(cloth_sold["revenue"]) == 300, "trader buys 1 cloth for 3.00")
	var linen_sold := production.sell_output("linen", 1.0)
	check(approx(float(linen_sold["units"]), 1.0) and int(linen_sold["revenue"]) == 350, "trader buys 1 linen for 3.50")
	# Treasury: paid 3.00 + 2.00 + 2.00, earned 5.00 + 3.00 + 3.50.
	check(society.treasury.balance("treasury") == start - 300 - 200 - 200 + 500 + 300 + 350,
		"leather and textiles net +2.50 for the treasury")
	check(production.invariant_violations().is_empty(), "workshop invariants hold after textiles")
	production.free()
	society.free()


# ------------------------------------------------------------------ 4. forged tools restock the market shelf

func test_tools_and_market_shelf() -> void:
	var society := make_society(4)
	var production := make_production(society)
	var start := society.treasury.balance("treasury")
	# Full chain: 2 iron ore + 1 coal -> 2 iron, then 1 iron + 1 wood -> 1 axe.
	production.buy_inputs_for(&"recipe_iron")
	var iron_order := production.queue_order(&"recipe_iron")
	production.advance(30.0)
	check(production.orders[iron_order]["status"] == ProductionManager.STATUS_COMPLETED
		and approx(float(production.store.get("iron", 0.0)), 2.0), "smelting gives the blacksmith 2 iron")
	var wood := production.buy_input("wood", 2.0)
	check(bool(wood["ok"]) and int(wood["cost"]) == 400, "2 wood cost 4.00 from the trader")
	check(production.can_queue(&"recipe_tool_axe"), "the axe recipe can start with iron and wood in the store")
	# 1 iron + 1 wood -> 1 axe in 25 s.
	var axe_order := production.queue_order(&"recipe_tool_axe")
	check(axe_order > 0 and production.workshop_busy(&"blacksmith"), "axe order starts in the blacksmith")
	check(approx(float(production.store.get("iron", 0.0)), 1.0)
		and approx(float(production.store.get("wood", 0.0)), 1.0), "the blacksmith consumes 1 iron and 1 wood once")
	check(production.queue_order(&"recipe_tool_hoe") == -1, "the busy blacksmith refuses a second tool order")
	check(not production.store_has("tool_axe", 0.5), "no axe exists before the order completes")
	production.advance(24.9)
	check(approx(float(production.store.get("tool_axe", 0.0)), 0.0), "no axe before 25 s")
	production.advance(0.1)
	check(production.orders[axe_order]["status"] == ProductionManager.STATUS_COMPLETED
		and approx(float(production.store.get("tool_axe", 0.0)), 1.0), "25 s yields exactly 1 axe")
	production.advance(60.0)
	check(approx(float(production.store.get("tool_axe", 0.0)), 1.0), "the completed axe order never produces twice")
	# The trader buys the axe at its base price and puts it on the market shelf.
	var shelf_before := int(society.market.item_stock.get("tool_axe", 0))
	var sold := production.sell_output("tool_axe", 1.0)
	check(approx(float(sold["units"]), 1.0) and int(sold["revenue"]) == 700, "trader buys the axe for 7.00")
	check(int(society.market.item_stock.get("tool_axe", 0)) == shelf_before + 1,
		"the sold axe is placed on the market shelf (%d -> %d)" % [shelf_before, shelf_before + 1])
	check(approx(float(society.market.trader_bought.get("tool_axe", 0.0)), 1.0), "the yearly tool counter counts the axe")
	check(not production.store_has("tool_axe", 0.1), "the sold axe leaves the store")
	check(society.treasury.balance("treasury") == start - 500 - 400 + 700,
		"the axe chain nets +2.00 over the 5.00 iron run and 4.00 wood (7.00 sale, 9.00 paid)")
	check(str(society.treasury.ledger[-1]["reason"]) == "trader_buy", "the tool sale is logged through the ledger")
	# A household can now buy that axe from the shelf.
	check(society.treasury.transfer("treasury", "house_1", 700, "test_grant"), "grant 7.00 to household 1")
	var items_before := society.items.size()
	var bought_id := society.household_buy_item(1, &"tool_axe")
	check(bought_id > 0 and society.items.has(bought_id), "household 1 buys the shelf axe as a real item instance")
	check(society.items.size() == items_before + 1
		and int(society.market.item_stock.get("tool_axe", 0)) == shelf_before,
		"the shelf loses the axe and exactly one item instance is created")
	check(society.treasury.balance("house_1") == 0 and society.treasury.balance("trader") > 0,
		"the household pays the trader 7.00")
	# Yearly limit caps tool sales; unsold tools stay in the store.
	production.store["tool_hoe"] = 30.0
	var hoe_shelf := int(society.market.item_stock.get("tool_hoe", 0))
	var capped := production.sell_output("tool_hoe", 30.0)
	check(approx(float(capped["units"]), 20.0) and int(capped["revenue"]) == 12000,
		"trader buys only its yearly limit of hoes (20) for 6.00 each")
	check(approx(float(production.store["tool_hoe"]), 10.0), "hoes above the limit stay in the store")
	check(int(society.market.item_stock.get("tool_hoe", 0)) == hoe_shelf + 20, "only the 20 sold hoes reach the shelf")
	check(approx(float(production.sell_output("tool_hoe", 10.0)["units"]), 0.0), "an exhausted tool limit buys nothing more")
	check(approx(float(production.sell_output("planks", 1.0)["units"]), 0.0), "goods the store does not own cannot be sold")
	check(production.invariant_violations().is_empty(), "workshop invariants hold after tools")
	production.free()
	society.free()


# ------------------------------------------------------------------ 5. bridge to the military equipment store

func test_military_supply_bridge() -> void:
	var world := make_world(5)
	var society: PopulationManager = world["society"]
	var production: ProductionManager = world["production"]
	var equipment: EquipmentManager = world["equipment"]
	# Smelt 2 iron in the civilian workshop.
	production.buy_inputs_for(&"recipe_iron")
	production.queue_order(&"recipe_iron")
	production.advance(30.0)
	check(approx(float(production.store.get("iron", 0.0)), 2.0), "civilian smelter produced 2 iron")
	var armoury_iron_before := float(equipment.store.get("iron", 0.0))
	var treasury_before := society.treasury.balance("treasury")
	var ledger_before := society.treasury.ledger.size()
	check(production.can_supply_military("iron") and production.can_supply_military("leather")
		and production.can_supply_military("cloth") and production.can_supply_military("copper"),
		"iron, copper, leather and cloth are armoury materials")
	check(not production.can_supply_military("planks") and not production.can_supply_military("linen"),
		"planks and linen are not armoury materials")
	var moved := production.supply_military("iron", 2.0)
	check(approx(moved, 2.0), "delivering 2 iron moves exactly 2 units")
	check(approx(float(production.store.get("iron", 0.0)), 0.0)
		and approx(float(equipment.store.get("iron", 0.0)), armoury_iron_before + 2.0),
		"the same 2 iron leave the workshop store and enter the armoury store")
	check(society.treasury.balance("treasury") == treasury_before
		and society.treasury.ledger.size() == ledger_before, "an internal delivery moves no coins")
	check(approx(production.supply_military("iron", 5.0), 0.0), "an empty store cannot deliver more iron")
	check(approx(production.supply_military("planks", 5.0), 0.0), "non-material goods are refused")
	check(production.supply_military("iron", 0.0) == 0.0 and production.supply_military("iron", -1.0) == 0.0,
		"zero and negative amounts are refused")
	# The armoury workshop consumes the delivered iron: 1 spear = 2 wood + 1 iron.
	var spear_job := equipment.queue_job(&"recipe_weapon_spear", &"woodworking")
	check(spear_job > 0, "the armoury starts a spear job with the delivered iron")
	check(approx(float(equipment.store.get("iron", 0.0)), armoury_iron_before + 1.0),
		"the spear job consumes exactly 1 of the delivered iron")
	var instances_before := equipment.instances.size()
	equipment.advance(30.0)
	check(equipment.instances.size() == instances_before + 1, "the spear job completes with one new instance")
	equipment.advance(60.0)
	check(equipment.instances.size() == instances_before + 1, "the completed spear job never creates a second instance")
	# Without an attached armoury the delivery is refused and nothing leaves the store.
	production.store["leather"] = 2.0
	production.equipment = null
	check(production.supply_military("leather", 2.0) == 0.0 and approx(float(production.store.get("leather", 0.0)), 2.0),
		"without an armoury the leather stays in the workshop store")
	check(not production.can_supply_military("leather"), "no delivery button without an armoury")
	check(production.invariant_violations().is_empty(), "workshop invariants hold after the delivery")
	free_world(world)


# ------------------------------------------------------------------ 6. save/load and old saves

func test_save_load_and_old_saves() -> void:
	var society := make_society(6)
	var production := make_production(society)
	production.buy_inputs_for(&"recipe_iron")
	production.queue_order(&"recipe_iron")
	production.advance(10.0)
	production.buy_inputs_for(&"recipe_leather")
	production.queue_order(&"recipe_leather")
	production.advance(5.0)
	check(production.workshop_busy(&"smelter") and production.workshop_busy(&"tannery"),
		"smelter and tannery both run before the save")
	var copy_society := make_society(9)
	copy_society.from_dict(JSON.parse_string(JSON.stringify(society.to_dict())))
	var copy := make_production(copy_society)
	copy.from_dict(JSON.parse_string(JSON.stringify(production.to_dict())))
	check(copy.workshop_busy(&"smelter") and copy.workshop_busy(&"tannery")
		and not copy.workshop_busy(&"weaver") and not copy.workshop_busy(&"blacksmith"),
		"new workshop occupancy survives save/load")
	check(approx(float(copy.store.get("raw_hide", 0.0)), 0.0)
		and approx(float(copy.orders[2]["progress"]), 5.0), "tannery progress survives save/load")
	copy.advance(14.0)
	check(approx(float(copy.store.get("iron", 0.0)), 0.0)
		and approx(float(copy.store.get("leather", 0.0)), 0.0), "14 s more completes neither order")
	copy.advance(1.0)
	check(approx(float(copy.store.get("iron", 0.0)), 2.0)
		and copy.orders[1]["status"] == ProductionManager.STATUS_COMPLETED
		and copy.orders[2]["status"] == ProductionManager.STATUS_IN_PROGRESS,
		"the loaded smelter order completes once (2 iron) while the tannery still runs")
	copy.advance(5.0)
	check(approx(float(copy.store.get("leather", 0.0)), 2.0)
		and copy.orders[2]["status"] == ProductionManager.STATUS_COMPLETED, "the loaded tannery order completes once (2 leather)")
	copy.advance(100.0)
	check(approx(float(copy.store.get("leather", 0.0)), 2.0) and approx(float(copy.store.get("iron", 0.0)), 2.0)
		and copy.production_records.size() == 2, "loaded completed orders never produce again")
	check(copy.invariant_violations().is_empty(), "invariants hold after load")
	# An older save has no entries for the new workshops: they load free and accept orders.
	var old_data: Dictionary = JSON.parse_string(JSON.stringify(production.to_dict()))
	var workshop_order: Dictionary = old_data["workshop_order"]
	for key in ["smelter", "tannery", "weaver", "blacksmith"]:
		workshop_order.erase(key)
	var old_copy := make_production(copy_society)
	old_copy.from_dict(old_data)
	check(not old_copy.workshop_busy(&"smelter") and not old_copy.workshop_busy(&"tannery")
		and not old_copy.workshop_busy(&"weaver") and not old_copy.workshop_busy(&"blacksmith"),
		"old saves without the industry workshops load them free")
	old_copy.store["iron_ore"] = 2.0
	old_copy.store["coal"] = 1.0
	check(old_copy.queue_order(&"recipe_iron") > 0, "an old save can start an industry order after loading")
	check(old_copy.invariant_violations().is_empty(), "invariants hold for an old save")
	copy.free()
	old_copy.free()
	copy_society.free()
	production.free()
	society.free()


# ------------------------------------------------------------------ 7. workshop panel

func rows_with_meta(node: Node, key: String, out: Array) -> void:
	for child in node.get_children():
		if child.has_meta(key):
			out.append(child)
		rows_with_meta(child, key, out)


func find_row(rows: Array, recipe_id: String) -> Node:
	for row in rows:
		if str(row.get_meta("recipe_id")) == recipe_id:
			return row
	return null


func test_panel_flow() -> void:
	var world := make_world(7)
	var society: PopulationManager = world["society"]
	var production: ProductionManager = world["production"]
	var equipment: EquipmentManager = world["equipment"]
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var panel := ProductionPanel.new()
	layer.add_child(panel)
	panel.setup(production)
	await process_frame
	var rows: Array = []
	rows_with_meta(panel, "recipe_id", rows)
	check(rows.size() == 14, "workshop panel lists all fourteen recipes (%d rows)" % rows.size())
	var iron_row := find_row(rows, "recipe_iron")
	check(iron_row != null, "iron recipe row exists")
	if iron_row != null:
		var buy := iron_row.find_child("BuyButton", true, false) as Button
		var start := iron_row.find_child("StartButton", true, false) as Button
		var sell := iron_row.find_child("SellButton", true, false) as Button
		var deliver := iron_row.find_child("DeliverButton", true, false) as Button
		check(buy != null and start != null and sell != null and deliver != null,
			"iron row has buy, start, sell and deliver buttons")
		check(deliver.visible, "iron row offers the armoury delivery")
		check(buy.text == "Buy 5.00", "iron Buy button shows the raw input cost (%s)" % buy.text)
		check(not buy.disabled and start.disabled and sell.disabled, "only Buy is enabled before the run")
		buy.pressed.emit()
		check(approx(float(production.store.get("iron_ore", 0.0)), 2.0)
			and approx(float(production.store.get("coal", 0.0)), 1.0), "Buy button buys 2 iron ore and 1 coal")
		check(not start.disabled and buy.disabled, "Start is enabled once the raw inputs are stored")
		start.pressed.emit()
		check(production.workshop_busy(&"smelter"), "Start button queues the iron order")
		production.advance(15.0)
		panel.refresh()
		check((iron_row.find_child("RecipeStatus", true, false) as Label).text == "50%",
			"status label shows order progress")
		var copper_row := find_row(rows, "recipe_copper")
		if copper_row != null:
			check((copper_row.find_child("RecipeStatus", true, false) as Label).text == "busy",
				"the other smelter recipe shows busy, not the iron progress")
		production.advance(15.0)
		panel.refresh()
		check((iron_row.find_child("RecipeStatus", true, false) as Label).text == "idle"
			and not sell.disabled and sell.text == "Sell 2", "completed order enables Sell with 2 iron")
		if copper_row != null:
			check((copper_row.find_child("RecipeStatus", true, false) as Label).text == "idle",
				"the other smelter recipe returns to idle when the smelter is free")
		check(not deliver.disabled and deliver.text == "Deliver 2", "completed order enables Deliver with 2 iron")
		deliver.pressed.emit()
		check(approx(float(production.store.get("iron", 0.0)), 0.0)
			and approx(float(equipment.store.get("iron", 0.0)), 14.0), "Deliver moves the 2 iron to the armoury store")
		check(deliver.disabled, "Deliver is disabled when the store is empty")
	var planks_row := find_row(rows, "recipe_planks")
	if planks_row != null:
		var planks_deliver := planks_row.find_child("DeliverButton", true, false) as Button
		check(planks_deliver != null and not planks_deliver.visible, "planks row has no armoury delivery")
	var axe_row := find_row(rows, "recipe_tool_axe")
	check(axe_row != null, "axe recipe row exists")
	if axe_row != null:
		var axe_buy := axe_row.find_child("BuyButton", true, false) as Button
		var axe_start := axe_row.find_child("StartButton", true, false) as Button
		var axe_sell := axe_row.find_child("SellButton", true, false) as Button
		check(axe_buy.text == "Buy 2.00", "tool Buy button shows only the raw wood cost (%s)" % axe_buy.text)
		axe_buy.pressed.emit()
		check(approx(float(production.store.get("wood", 0.0)), 1.0), "Buy button buys the wood for one axe")
		check(axe_start.disabled and axe_buy.disabled, "an axe cannot start without iron and Buy cannot buy iron")
		production.store["iron"] = 1.0
		panel.refresh()
		check(not axe_start.disabled, "Start enables once the smelted iron is in the store")
		axe_start.pressed.emit()
		production.advance(25.0)
		panel.refresh()
		check((axe_row.find_child("RecipeStatus", true, false) as Label).text == "idle"
			and axe_sell.text == "Sell 1" and not axe_sell.disabled, "the forged axe can be sold")
		var shelf_before := int(society.market.item_stock.get("tool_axe", 0))
		axe_sell.pressed.emit()
		check(int(society.market.item_stock.get("tool_axe", 0)) == shelf_before + 1,
			"Sell on a tool row restocks the market shelf")
	panel.queue_free()
	layer.queue_free()
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 8. copper equipment (kettle hat)

func test_copper_equipment() -> void:
	var world := make_world(8)
	var society: PopulationManager = world["society"]
	var production: ProductionManager = world["production"]
	var military: MilitaryManager = world["military"]
	var equipment: EquipmentManager = world["equipment"]
	# Definition, recipe, salvage and shelf data.
	check(equipment.definitions.has(&"helmet_kettle"), "kettle hat equipment definition is loaded")
	var kettle: EquipmentDefinition = equipment.definitions.get(&"helmet_kettle")
	check(kettle != null and kettle.display_name == "Kettle Hat" and kettle.category == &"head_armor"
		and kettle.compatible_slots == [&"HEAD"] and approx(float(kettle.base_attributes.get("protection", 0.0)), 9.0)
		and int(kettle.base_market_value) == 750, "kettle hat is head armour with protection 9 and value 7.50")
	var kettle_recipe: ProductionRecipe = equipment.recipes.get(&"recipe_helmet_kettle")
	check(kettle_recipe != null and kettle_recipe.output_definition_id == &"helmet_kettle"
		and kettle_recipe.inputs == {"iron": 1.0, "copper": 1.0}
		and kettle_recipe.required_workshop_type == &"metalworking" and approx(kettle_recipe.base_duration, 35.0),
		"kettle hat recipe consumes 1 iron + 1 copper in the metalworking workshop (35 s)")
	check(equipment.salvage_recipes.has(&"salvage_helmet_kettle"), "kettle hat salvage recipe is loaded")
	check(int(society.market.item_stock.get("helmet_kettle", 0)) == 4, "the market shelf stocks 4 kettle hats")
	check(ItemIconCatalog.slug_for(&"helmet_kettle", "equipment") == "kettle_hat"
		and ResourceLoader.exists("res://icons/items/kettle_hat.svg"), "kettle hat uses the kettle_hat icon")
	check(int(EquipmentManager.MATERIAL_PRICES.get("copper", 0)) == 500, "copper is an armoury material at 5.00")
	check(approx(float(equipment.store.get("copper", -1.0)), 6.0), "the armoury starts with 6 copper")
	# Copper from the civilian smelter reaches the armoury through the delivery bridge.
	production.buy_inputs_for(&"recipe_copper")
	production.queue_order(&"recipe_copper")
	production.advance(30.0)
	check(approx(float(production.store.get("copper", 0.0)), 2.0), "civilian smelter produced 2 copper")
	check(production.can_supply_military("copper"), "copper is accepted as an armoury material")
	var armoury_copper_before := float(equipment.store.get("copper", 0.0))
	var moved := production.supply_military("copper", 2.0)
	check(approx(moved, 2.0) and approx(float(equipment.store.get("copper", 0.0)), armoury_copper_before + 2.0),
		"2 copper are delivered to the armoury store")
	var armoury_iron_before := float(equipment.store.get("iron", 0.0))
	var instances_before := equipment.instances.size()
	var job := equipment.queue_job(&"recipe_helmet_kettle", &"metalworking")
	check(job > 0, "the armoury starts a kettle hat job")
	check(approx(float(equipment.store.get("iron", 0.0)), armoury_iron_before - 1.0)
		and approx(float(equipment.store.get("copper", 0.0)), armoury_copper_before + 1.0),
		"the job consumes 1 iron and 1 copper once")
	equipment.advance(34.9)
	check(equipment.instances.size() == instances_before, "no kettle hat before 35 s")
	equipment.advance(0.1)
	check(equipment.instances.size() == instances_before + 1, "35 s completes exactly one kettle hat")
	var instance_id := 0
	for id in equipment.instances:
		if (equipment.instances[id] as EquipmentInstance).definition_id == &"helmet_kettle":
			instance_id = int(id)
	check(instance_id > 0, "the new instance is a kettle hat")
	equipment.advance(100.0)
	check(equipment.instances.size() == instances_before + 1, "the completed job never produces a second kettle hat")
	# Combat: a carried kettle hat counts as a helmet with the kettle hat armour profile.
	var combat := CombatManager.new()
	combat.setup(society, military, null, 1)
	check(combat.armors.has(&"kettle_hat") and combat.armors.size() == 8,
		"the kettle hat combat armour profile is loaded (8 armour profiles)")
	var without := combat.gear_for(1)
	check(not bool(without["has_helmet"]), "a villager without a helmet has no helmet protection")
	check(equipment.assign_item(1, instance_id, &"HEAD"), "soldier 1 wears the kettle hat in the HEAD slot")
	var with_hat := combat.gear_for(1)
	check(bool(with_hat["has_helmet"]) and approx(float(with_hat["protection"]), 0.09, 0.0001),
		"the carried kettle hat gives helmet protection 0.09")
	check(approx(float(with_hat["speed_penalty"]), 0.01, 0.0001), "the kettle hat adds 0.01 speed penalty")
	# Salvage returns the iron of the bowl (copper is not recovered), once.
	check(equipment.unassign_item(1, &"HEAD"), "the kettle hat goes back to storage")
	var iron_store_before := float(equipment.store.get("iron", 0.0))
	var salvaged := equipment.salvage_item(instance_id)
	check(bool(salvaged.get("ok", false)) and int(salvaged["outputs"].get("iron", 0)) == 1
		and not salvaged["outputs"].has("copper"), "salvaging returns 1 iron and no copper")
	check(approx(float(equipment.store.get("iron", 0.0)), iron_store_before + 1.0), "the salvaged iron enters the armoury store")
	check(not bool(equipment.salvage_item(instance_id).get("ok", true)), "a salvaged kettle hat cannot be salvaged again")
	combat.free()
	free_world(world)


func _init() -> void:
	test_recipes_and_market()
	test_iron_and_copper_chains()
	test_leather_and_textiles()
	test_tools_and_market_shelf()
	test_military_supply_bridge()
	test_save_load_and_old_saves()
	await test_panel_flow()
	test_copper_equipment()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
