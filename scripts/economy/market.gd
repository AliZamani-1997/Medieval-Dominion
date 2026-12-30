class_name Market
extends RefCounted
## Fixed-price market with a limited yearly trader (Society System §6).
## Prices and trader limits are in resource units and hundredths of a coin.

const PRICES: Dictionary = {
	"food": 100, "wood": 200, "stone": 300,
	# S8 workshop goods: raw clay and processed planks, firewood, flour, bread, bricks.
	"clay": 100, "planks": 600, "firewood": 200, "flour": 400, "bread": 400, "bricks": 400,
	# S10 industry goods: ores, fuel and raw animal/fibre inputs, processed metals and textiles.
	# Processed metal and textile prices equal the armoury material prices (EquipmentManager).
	"iron_ore": 200, "copper_ore": 200, "coal": 100, "raw_hide": 100, "raw_wool": 100, "flax": 100,
	"iron": 500, "copper": 500, "leather": 250, "cloth": 300, "linen": 350,
}
const TRADER_LIMITS: Dictionary = {
	"food": 200.0, "wood": 100.0, "stone": 80.0,
	"clay": 60.0, "planks": 60.0, "firewood": 100.0, "flour": 60.0, "bread": 80.0, "bricks": 50.0,
	"iron_ore": 60.0, "copper_ore": 40.0, "coal": 80.0, "raw_hide": 60.0, "raw_wool": 60.0, "flax": 40.0,
	"iron": 50.0, "copper": 30.0, "leather": 50.0, "cloth": 40.0, "linen": 40.0,
	# S10 forged tools: the trader buys them to restock its market shelf (item_stock).
	"tool_axe": 20.0, "tool_pickaxe": 20.0, "tool_hoe": 20.0, "tool_hammer": 20.0,
}
## Finite stock of manufactured goods held by the market (a purchase requires real stock).
const ITEM_STOCK_DEFAULT: Dictionary = {
	"clothing_tunic": 100, "clothing_shoes": 100, "clothing_cloak": 60, "clothing_cap": 60,
	"tool_axe": 40, "tool_pickaxe": 40, "tool_hoe": 40, "tool_hammer": 40,
	"furniture_bed": 20, "furniture_blanket": 40, "furniture_pot": 30, "furniture_chest": 20,
	# Military equipment on the market shelves (citizens may buy personal equipment, M04).
	"weapon_club": 10, "weapon_spear": 10, "weapon_sword": 6, "weapon_bow": 6,
	"shield_wooden": 8, "armor_gambeson": 8, "armor_mail": 4, "helmet_iron": 6, "helmet_kettle": 4,
	"boots_leather": 10,
}

## Units bought by the trader this year per good (one zero entry per trader limit).
var trader_bought: Dictionary = {}
## Units of manufactured goods on the market shelves.
var item_stock: Dictionary = ITEM_STOCK_DEFAULT.duplicate()


func _init() -> void:
	for good in TRADER_LIMITS:
		trader_bought[good] = 0.0


func take_item(item_id: String) -> bool:
	## Seller must own available stock (Closed Living Economy §10.2).
	if int(item_stock.get(item_id, 0)) <= 0:
		return false
	item_stock[item_id] = int(item_stock[item_id]) - 1
	return true


func return_item(item_id: String) -> void:
	item_stock[item_id] = int(item_stock.get(item_id, 0)) + 1


func reset_year() -> void:
	for good in trader_bought:
		trader_bought[good] = 0.0


func trader_remaining(good: String) -> float:
	return maxf(0.0, float(TRADER_LIMITS.get(good, 0.0)) - float(trader_bought.get(good, 0.0)))


func sell_to_trader(household_account: String, good: String, amount: float, treasury: Treasury) -> Dictionary:
	## Trader buys up to its remaining yearly limit at the fixed price.
	var sold := minf(amount, trader_remaining(good))
	if sold <= 0.0001 or not PRICES.has(good):
		return {"units": 0.0, "revenue": 0}
	var revenue := roundi(sold * float(PRICES[good]))
	if not treasury.transfer("trader", household_account, revenue, "trader_buy"):
		return {"units": 0.0, "revenue": 0}
	trader_bought[good] = float(trader_bought.get(good, 0.0)) + sold
	return {"units": sold, "revenue": revenue}


func buy_from_trader(household_account: String, good: String, amount: float, treasury: Treasury) -> Dictionary:
	## Household buys what it can afford at the fixed price; partial purchase allowed.
	if amount <= 0.0001 or not PRICES.has(good):
		return {"units": 0.0, "cost": 0}
	var price := float(PRICES[good])
	var affordable := float(treasury.balance(household_account)) / price
	var units := minf(amount, affordable)
	if units <= 0.0001:
		return {"units": 0.0, "cost": 0}
	var cost := mini(treasury.balance(household_account), roundi(units * price))
	if cost <= 0 or not treasury.transfer(household_account, "trader", cost, "trader_sell"):
		return {"units": 0.0, "cost": 0}
	return {"units": units, "cost": cost}
