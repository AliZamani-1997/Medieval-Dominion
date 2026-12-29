extends SceneTree
## Headless rule checks for the M01 Society MVP.
## Run: godot --headless --path . --script res://tests/test_society.gd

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


func set_average(person: PersonData) -> void:
	## Average worker: aptitude 1.0 for every MVP job, no modifiers.
	person.age = 25
	person.attributes = {
		"strength": 50, "speed": 50, "technical": 50, "intellect": 50, "resilience": 50,
		"literacy": 0, "knowledge": 50, "religiousness": 50,
	}
	person.skills = {}
	person.pregnant = false


func assign_table_jobs(society: PopulationManager) -> void:
	## Family A: woodcutter + farmer, B: quarryman + farmer, C: builder + farmer, D: guard + farmer.
	var plan: Array[StringName] = [
		&"woodcutter", &"farmer", &"quarryman", &"farmer",
		&"builder", &"farmer", &"guard", &"farmer",
	]
	for index in plan.size():
		society.assign_job(index + 1, plan[index])


func test_woodcutter_example() -> void:
	var society := make_society(1, false)
	var person: PersonData = society.persons[1]
	set_average(person)
	person.attributes["strength"] = 80
	person.attributes["speed"] = 50
	var job: JobDefinition = society.jobs[&"woodcutter"]
	var output := SocietyRules.job_output(person, job, 70.0)
	check(absf(output - 24.2) < 0.01, "woodcutter Str 80 / Speed 50 gives 24.2 wood per season (got %.3f)" % output)


func test_founder_setup() -> void:
	var society := make_society(7, true)
	check(society.persons.size() == 8, "eight founders")
	check(society.households.size() == 4, "four founding households")
	check(society.treasury.balance("treasury") == 100000, "treasury starts at 1000 coins")
	for household in society.households.values():
		check(household.member_ids.size() == 2, "%s has two members" % household.name)
		check(absf(float(household.stock["food"]) - 30.0) < 0.001, "%s starts with 30 food" % household.name)
		check(absf(float(household.stock["wood"]) - 8.0) < 0.001, "%s starts with 8 wood" % household.name)
		var first: PersonData = society.persons[household.member_ids[0]]
		var second: PersonData = society.persons[household.member_ids[1]]
		check(first.partner_id == second.id and second.partner_id == first.id, "%s is a couple" % household.name)
		for member_id in household.member_ids:
			var person: PersonData = society.persons[member_id]
			check(person.age >= 18 and person.age <= 25, "%s age 18-25" % person.name)
			check(person.household_id == household.id, "%s belongs to the household" % person.name)
			check(person.job_id == &"", "%s starts idle" % person.name)
			for key in SocietyRules.BORN_WITH:
				var value := int(person.attributes[key])
				check(value >= 20 and value <= 85, "%s %s born-with 20-80 plus sex offset" % [person.name, key])


func test_job_assignment_and_fit() -> void:
	var society := make_society(2, false)
	check(society.assign_job(1, &"farmer"), "assign valid job")
	check(society.persons[1].job_id == &"farmer", "job stored on the person")
	check(not society.assign_job(1, &"wizard"), "unknown job rejected")
	check(society.persons[1].job_id == &"farmer", "rejected job keeps the old job")
	check(society.assign_job(1, &""), "idle allowed")
	check(society.persons[1].job_id == &"", "idle clears the job")
	check(not society.assign_job(999, &"farmer"), "unknown person rejected")
	var stars := society.fit_stars(society.persons[1], &"farmer")
	check(stars.length() == 5 and stars.contains("★"), "fit stars rendered (%s)" % stars)


func test_first_year_table() -> void:
	## Paper check of the documented first year (Society System §6): steady-state year,
	## average workers, zero starting stock, trader buys whatever neighbours don't.
	var society := make_society(1, false)
	for person in society.persons.values():
		set_average(person)
	assign_table_jobs(society)

	var expected := {
		"Family A": {"income": 18400, "fees": 6400, "tax": 1840, "firewood": 0, "saved": 10160},
		"Family B": {"income": 22000, "fees": 8400, "tax": 2200, "firewood": 1600, "saved": 9800},
		"Family C": {"income": 14000, "fees": 2400, "tax": 400, "firewood": 1600, "saved": 9600},
		"Family D": {"income": 14000, "fees": 2400, "tax": 400, "firewood": 1600, "saved": 9600},
	}
	var season_sum := 0.0
	for value in SocietyRules.FARM_MULTIPLIER.values():
		season_sum += float(value)

	var total_food_sold := 0.0
	var total_wood_sold := 0.0
	var total_stone_sold := 0.0
	var total_firewood_bought := 0.0
	var total_wages := 0
	var total_fees := 0
	var total_tax := 0

	for household in society.households.values():
		var produced: Dictionary = {"food": 0.0, "wood": 0.0, "stone": 0.0}
		var sales_revenue := 0
		var wages := 0
		for member_id in household.member_ids:
			var person: PersonData = society.persons[member_id]
			var job: JobDefinition = society.jobs[person.job_id]
			if job.product == &"":
				wages += job.wage * 4
				continue
			var good := String(job.product)
			var per_season := SocietyRules.job_output(person, job, 70.0)
			if job.id == &"farmer":
				produced[good] = float(produced[good]) + per_season * season_sum
			else:
				produced[good] = float(produced[good]) + per_season * 4.0
		var food_eaten := 0.0
		for member_id in household.member_ids:
			food_eaten += PopulationManager.FOOD_PER_ADULT * 4.0
		var wood_needed := (PopulationManager.FIREWOOD_PER_SEASON * 3.0 + PopulationManager.FIREWOOD_WINTER)
		var food_sold := maxf(0.0, float(produced["food"]) - food_eaten)
		var wood_sold := maxf(0.0, float(produced["wood"]) - wood_needed)
		var stone_sold := float(produced["stone"])
		sales_revenue += roundi(food_sold * float(Market.PRICES["food"]))
		sales_revenue += roundi(wood_sold * float(Market.PRICES["wood"]))
		sales_revenue += roundi(stone_sold * float(Market.PRICES["stone"]))
		var fees := roundi(float(produced["food"]) * float(PopulationManager.RESOURCE_FEES["food"]))
		fees += roundi(float(produced["wood"]) * float(PopulationManager.RESOURCE_FEES["wood"]))
		fees += roundi(float(produced["stone"]) * float(PopulationManager.RESOURCE_FEES["stone"]))
		var tax := roundi(sales_revenue * PopulationManager.SALES_TAX)
		var firewood_bought := roundi(maxf(0.0, wood_needed - float(produced["wood"])) * float(Market.PRICES["wood"]))
		var income := sales_revenue + wages
		var saved := income - fees - tax - firewood_bought
		var exp: Dictionary = expected[household.name]
		check(income == int(exp["income"]), "%s income %d (got %d)" % [household.name, exp["income"], income])
		check(fees == int(exp["fees"]), "%s resource fees %d (got %d)" % [household.name, exp["fees"], fees])
		check(tax == int(exp["tax"]), "%s sales tax %d (got %d)" % [household.name, exp["tax"], tax])
		check(firewood_bought == int(exp["firewood"]), "%s firewood bought %d (got %d)" % [household.name, exp["firewood"], firewood_bought])
		check(saved == int(exp["saved"]), "%s saved %d (got %d)" % [household.name, exp["saved"], saved])
		total_food_sold += food_sold
		total_wood_sold += wood_sold
		total_stone_sold += stone_sold
		total_firewood_bought += maxf(0.0, wood_needed - float(produced["wood"]))
		total_wages += wages
		total_fees += fees
		total_tax += tax

	# Market: neighbours buy the firewood first, the trader buys the rest within yearly limits.
	var trader_food := total_food_sold
	var trader_wood := total_wood_sold - total_firewood_bought
	var trader_stone := total_stone_sold
	check(trader_food <= float(Market.TRADER_LIMITS["food"]), "trader food %.0f within limit" % trader_food)
	check(trader_wood <= float(Market.TRADER_LIMITS["wood"]), "trader wood %.0f within limit" % trader_wood)
	check(trader_stone <= float(Market.TRADER_LIMITS["stone"]), "trader stone %.0f within limit" % trader_stone)
	var trader_paid := roundi(trader_food * 100.0 + trader_wood * 200.0 + trader_stone * 300.0)
	check(trader_paid == 43600, "trader paid 436 coins into the village (got %d)" % trader_paid)
	var treasury_delta := total_fees + total_tax - total_wages
	check(treasury_delta == 4440, "treasury gains 44.4 coins in the first year (got %d)" % treasury_delta)
	var village_gain := total_fees + total_tax - total_wages + 0
	village_gain += 10160 + 9800 + 9600 + 9600
	check(village_gain == 43600, "village coins gained equal what the trader paid (got %d)" % village_gain)


func test_season_loop_invariants() -> void:
	var society := make_society(3, true)
	for person in society.persons.values():
		set_average(person)
	assign_table_jobs(society)
	var seasons: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
	var start_village := society.treasury.total_village_coins()
	var trader_before := society.treasury.balance("trader")
	for step in 8:
		var season: String = seasons[step % 4]
		var year := 1 + step / 4
		var summary := society.process_season(season, year)
		check(int(summary["fees"]) > 0 and int(summary["wages"]) > 0, "%d %s settled fees and wages" % [year, season])
		for account_id in society.treasury.accounts:
			if account_id != "trader":
				check(society.treasury.balance(account_id) >= 0, "%s not negative" % account_id)
		for household in society.households.values():
			for good in household.stock:
				check(float(household.stock[good]) >= -0.0001, "%s %s stock never negative" % [household.name, good])
			check(household.satisfaction >= 0.0 and household.satisfaction <= 100.0, "%s satisfaction in range" % household.name)
		var village := society.treasury.total_village_coins()
		var trader_now := society.treasury.balance("trader")
		check(village - start_village == -(trader_now - trader_before), "coins change only through the trader (%d %s)" % [year, season])
		start_village = village
		trader_before = trader_now
	for good in society.market.trader_bought:
		check(float(society.market.trader_bought[good]) <= float(Market.TRADER_LIMITS[good]), "trader %s limit respected in year 2" % good)
	var ledger_ok := true
	for entry in society.treasury.ledger:
		if int(entry["amount"]) <= 0 or str(entry["reason"]) == "":
			ledger_ok = false
	check(ledger_ok and society.treasury.ledger.size() > 0, "ledger entries positive with a reason (%d entries)" % society.treasury.ledger.size())
	# Nobody under 18 is partnered.
	for person in society.persons.values():
		if person.partner_id >= 0:
			check(person.age >= 18, "%s (age %d) partnered only as adult" % [person.name, person.age])
	# Each person holds exactly one job (assignment replaces, never stacks).
	society.assign_job(1, &"farmer")
	society.assign_job(1, &"guard")
	check(society.persons[1].job_id == &"guard", "a person has one job at a time")


func _init() -> void:
	test_woodcutter_example()
	test_founder_setup()
	test_job_assignment_and_fit()
	test_first_year_table()
	test_season_loop_invariants()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
