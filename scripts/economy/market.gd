class_name Market
extends RefCounted
## Fixed-price market with a limited yearly trader (Society System §6).
## Prices and trader limits are in resource units and hundredths of a coin.

const PRICES: Dictionary = {"food": 100, "wood": 200, "stone": 300}
const TRADER_LIMITS: Dictionary = {"food": 200.0, "wood": 100.0, "stone": 80.0}

## Units bought by the trader this year per good.
var trader_bought: Dictionary = {"food": 0.0, "wood": 0.0, "stone": 0.0}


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
