class_name ProductionManager
extends Node
## S8 civilian workshops (Resource Economy §9–10, Closed Living Economy §11): the government
## buys raw inputs from the trader, runs data-driven recipes over simulation time and sells
## the processed goods to the trader within the yearly limits. Goods live in one store;
## money moves only through the treasury ledger.

signal state_changed

const RECIPE_DIR := "res://resources/production/recipes/"
const WORKSHOP_TYPES: Array[StringName] = [&"sawmill", &"splitter", &"mill", &"bakery", &"brickworks"]
const RAW_INPUTS: Array[String] = ["food", "wood", "stone", "clay"]
const STATUS_IN_PROGRESS := &"IN_PROGRESS"
const STATUS_COMPLETED := &"COMPLETED"
const RECORD_LIMIT := 200

var society: PopulationManager = null
var recipes: Dictionary = {}         # StringName -> WorkshopRecipe
var store: Dictionary = {}           # good -> units held by the government workshops
var orders: Dictionary = {}          # int -> order dictionary
var workshop_order: Dictionary = {}  # workshop type -> running order id (-1 = free)
var production_records: Array[Dictionary] = []
var next_order_id: int = 1


func setup(society_ref: PopulationManager) -> void:
	society = society_ref
	recipes.clear()
	_load_recipes()
	_reset_state()
	state_changed.emit()


func _load_recipes() -> void:
	var dir := DirAccess.open(RECIPE_DIR)
	if dir == null:
		return
	for file_name in dir.get_files():
		if not file_name.ends_with(".tres"):
			continue
		var recipe := load(RECIPE_DIR + file_name) as WorkshopRecipe
		if recipe != null and recipe.recipe_id != &"":
			recipes[recipe.recipe_id] = recipe


func _reset_state() -> void:
	store.clear()
	orders.clear()
	workshop_order.clear()
	for workshop in WORKSHOP_TYPES:
		workshop_order[workshop] = -1
	production_records.clear()
	next_order_id = 1


func recipe_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for recipe_id in recipes:
		ids.append(recipe_id)
	ids.sort()
	return ids


func workshop_busy(workshop_type: StringName) -> bool:
	return int(workshop_order.get(workshop_type, -1)) >= 0


func store_has(good: String, amount: float) -> bool:
	return float(store.get(good, 0.0)) + 0.0001 >= amount


func store_add(good: String, amount: float) -> void:
	store[good] = float(store.get(good, 0.0)) + amount


func store_take(good: String, amount: float) -> bool:
	if amount <= 0.0 or not store_has(good, amount):
		return false
	store[good] = maxf(0.0, float(store.get(good, 0.0)) - amount)
	return true


func buy_input(good: String, amount: float) -> Dictionary:
	## Government buys a raw input from the trader at the fixed price into the store.
	if society == null or amount <= 0.0 or not RAW_INPUTS.has(good) or not Market.PRICES.has(good):
		return {"ok": false, "units": 0.0, "cost": 0}
	var bought := society.market.buy_from_trader("treasury", good, amount, society.treasury)
	var units := float(bought["units"])
	if units <= 0.0:
		return {"ok": false, "units": 0.0, "cost": 0}
	store_add(good, units)
	state_changed.emit()
	return {"ok": true, "units": units, "cost": int(bought["cost"])}


func input_cost(recipe_id: StringName) -> int:
	## Coin cost of buying one run of inputs from the trader at fixed prices.
	if not recipes.has(recipe_id):
		return 0
	var recipe: WorkshopRecipe = recipes[recipe_id]
	var cost := 0
	for good in recipe.inputs:
		cost += roundi(float(recipe.inputs[good]) * float(Market.PRICES.get(str(good), 0)))
	return cost


func buy_inputs_for(recipe_id: StringName) -> int:
	## Buys the missing inputs for one run; returns the coins spent (0 when nothing was bought).
	if society == null or not recipes.has(recipe_id):
		return 0
	var recipe: WorkshopRecipe = recipes[recipe_id]
	var spent := 0
	for good in recipe.inputs:
		var needed := maxf(0.0, float(recipe.inputs[good]) - float(store.get(str(good), 0.0)))
		if needed <= 0.0001:
			continue
		var bought := buy_input(str(good), needed)
		if bool(bought["ok"]):
			spent += int(bought["cost"])
	return spent


func queue_order(recipe_id: StringName) -> int:
	## Starts one order: the workshop must be free and the store must hold every input.
	## Inputs are consumed once here; outputs are created once on completion.
	if society == null or not recipes.has(recipe_id):
		return -1
	var recipe: WorkshopRecipe = recipes[recipe_id]
	if workshop_busy(recipe.workshop_type):
		return -1
	if not _store_has_all(recipe.inputs):
		return -1
	_store_take_all(recipe.inputs)
	var order_id := next_order_id
	next_order_id += 1
	orders[order_id] = {
		"order_id": order_id, "recipe_id": recipe_id, "workshop_type": recipe.workshop_type,
		"progress": 0.0, "duration": recipe.base_duration, "status": STATUS_IN_PROGRESS,
	}
	workshop_order[recipe.workshop_type] = order_id
	state_changed.emit()
	return order_id


func _store_has_all(inputs: Dictionary) -> bool:
	for good in inputs:
		if not store_has(str(good), float(inputs[good])):
			return false
	return true


func can_queue(recipe_id: StringName) -> bool:
	## True when the recipe's workshop is free and every input is in the store.
	if society == null or not recipes.has(recipe_id):
		return false
	var recipe: WorkshopRecipe = recipes[recipe_id]
	return not workshop_busy(recipe.workshop_type) and _store_has_all(recipe.inputs)


func running_order(workshop_type: StringName) -> Dictionary:
	## The order a workshop is working on, or {} when it is free.
	var order_id := int(workshop_order.get(workshop_type, -1))
	if order_id < 0:
		return {}
	return orders.get(order_id, {})


func _store_take_all(inputs: Dictionary) -> void:
	for good in inputs:
		store_take(str(good), float(inputs[good]))


func advance(delta_seconds: float) -> void:
	## Progresses running orders in simulation seconds (0 while paused). Completion is
	## idempotent: a finished order adds its outputs exactly once and frees its workshop.
	if delta_seconds <= 0.0:
		return
	var changed := false
	for order_id in orders.keys():
		var order: Dictionary = orders[order_id]
		if order["status"] != STATUS_IN_PROGRESS:
			continue
		order["progress"] = float(order["progress"]) + delta_seconds
		var recipe: WorkshopRecipe = recipes.get(order["recipe_id"])
		if recipe != null and float(order["progress"]) + 0.0001 >= float(order["duration"]):
			order["status"] = STATUS_COMPLETED
			for good in recipe.outputs:
				store_add(str(good), float(recipe.outputs[good]))
			workshop_order[order["workshop_type"]] = -1
			production_records.append({
				"order_id": int(order["order_id"]), "recipe_id": order["recipe_id"],
				"inputs": recipe.inputs.duplicate(), "outputs": recipe.outputs.duplicate(),
			})
			if production_records.size() > RECORD_LIMIT:
				production_records = production_records.slice(production_records.size() - RECORD_LIMIT)
			changed = true
	if changed:
		state_changed.emit()


func sell_output(good: String, amount: float) -> Dictionary:
	## Government sells a stored good to the trader; the yearly trader limit applies and the
	## revenue goes to the treasury through the ledger.
	if society == null or amount <= 0.0 or not store_has(good, amount):
		return {"units": 0.0, "revenue": 0}
	if not Market.PRICES.has(good) or society.market.trader_remaining(good) <= 0.0001:
		return {"units": 0.0, "revenue": 0}
	var sell_amount := minf(amount, float(store.get(good, 0.0)))
	var sold := society.market.sell_to_trader("treasury", good, sell_amount, society.treasury)
	var units := float(sold["units"])
	if units > 0.0:
		store_take(good, units)
		state_changed.emit()
	return sold


func invariant_violations() -> Array[String]:
	## Store stock is never negative and every busy workshop points at a running order.
	var problems: Array[String] = []
	for good in store:
		if float(store[good]) < -0.0001:
			problems.append("negative store stock for %s" % str(good))
	for workshop in WORKSHOP_TYPES:
		var order_id := int(workshop_order.get(workshop, -1))
		if order_id >= 0:
			var order: Dictionary = orders.get(order_id, {})
			if order.is_empty() or order["status"] != STATUS_IN_PROGRESS or order["workshop_type"] != workshop:
				problems.append("workshop %s points at an invalid order %d" % [str(workshop), order_id])
	return problems


func to_dict() -> Dictionary:
	return {
		"store": store.duplicate(true),
		"orders": orders.duplicate(true),
		"workshop_order": workshop_order.duplicate(true),
		"production_records": production_records.duplicate(true),
		"next_order_id": next_order_id,
	}


func from_dict(data: Dictionary) -> void:
	store.clear()
	for good in data.get("store", {}):
		store[str(good)] = float(data["store"][good])
	orders.clear()
	for key in data.get("orders", {}):
		var raw: Dictionary = data["orders"][key]
		orders[int(key)] = {
			"order_id": int(raw.get("order_id", int(key))),
			"recipe_id": StringName(str(raw.get("recipe_id", ""))),
			"workshop_type": StringName(str(raw.get("workshop_type", ""))),
			"progress": float(raw.get("progress", 0.0)),
			"duration": float(raw.get("duration", 0.0)),
			"status": StringName(str(raw.get("status", ""))),
		}
	workshop_order.clear()
	var saved_workshops: Dictionary = data.get("workshop_order", {})
	for workshop in WORKSHOP_TYPES:
		workshop_order[workshop] = int(saved_workshops.get(str(workshop), -1))
	production_records.clear()
	for record in data.get("production_records", []):
		production_records.append((record as Dictionary).duplicate(true))
	next_order_id = int(data.get("next_order_id", 1))
	state_changed.emit()
