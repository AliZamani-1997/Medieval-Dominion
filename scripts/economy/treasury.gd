class_name Treasury
extends RefCounted
## Single money ledger (Society System §6, §10).
## Every coin movement goes through transfer(); amounts are integer hundredths of a coin.
## Accounts: "treasury", "house_<id>" and the external "trader" (may go negative: new coins enter there).

var accounts: Dictionary = {}
var ledger: Array[Dictionary] = []
var season_label: String = ""


func open_account(account_id: String, initial: int = 0) -> void:
	accounts[account_id] = initial


func balance(account_id: String) -> int:
	return int(accounts.get(account_id, 0))


func total_village_coins() -> int:
	## Coins held by the village (treasury plus households); trader is external.
	var total := 0
	for account_id in accounts:
		if account_id != "trader":
			total += int(accounts[account_id])
	return total


func transfer(from_id: String, to_id: String, amount: int, reason: String) -> bool:
	if amount <= 0 or from_id == to_id:
		return false
	if not accounts.has(from_id) or not accounts.has(to_id):
		return false
	if from_id != "trader" and balance(from_id) < amount:
		return false
	accounts[from_id] = balance(from_id) - amount
	accounts[to_id] = balance(to_id) + amount
	ledger.append({
		"season": season_label,
		"from": from_id,
		"to": to_id,
		"amount": amount,
		"reason": reason,
	})
	EventBus.shared().money_transferred.emit(from_id, to_id, amount, reason)
	return true
