extends SceneTree
## S5 gate checks (Family and Generational System, New_Roadmap S5):
##   * a 200-season headless run with a simple auto-player (assigns jobs, pairs adults, builds
##     houses) finishes with no invariant failure;
##   * inheritance keeps every hundredth (exact equal shares, remainder to the lowest PersonID,
##     debts paid first, debt beyond assets written off, food/wood reserves inherited, no heirs
##     -> treasury, no coins created);
##   * the S5 checklist: aging and life stages, youth apprenticeship at 0.5 output, elder 0.7,
##     new households take 20% of family savings, death chance from 55 at (age - 54)% modified
##     by hunger/cold/healer/health, kinship check, newcomers into empty houses at 60+ mood.
## Run: godot --headless --path . --script res://tests/test_s5_generations_gate.gd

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


# ------------------------------------------------------------------ helpers

func make_society(seed_value: int, with_stock: bool = true) -> PopulationManager:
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


func add_person(society: PopulationManager, sex: PersonData.Sex, age: int,
		religiousness: float = 50.0, father_id: int = -1, mother_id: int = -1,
		household_id: int = -1) -> PersonData:
	var person := PersonData.new()
	person.id = society.next_person_id
	society.next_person_id += 1
	person.name = "Extra%d" % person.id
	person.sex = sex
	person.age = age
	person.father_id = father_id
	person.mother_id = mother_id
	person.household_id = household_id
	set_average(person, religiousness)
	person.age = age
	society.persons[person.id] = person
	if household_id >= 0 and society.households.has(household_id):
		var household: HouseholdData = society.households[household_id]
		household.member_ids.append(person.id)
		person.family_id = household.id
	return person


func new_household(society: PopulationManager, household_name: String) -> HouseholdData:
	var household := HouseholdData.new()
	household.id = society.next_household_id
	society.next_household_id += 1
	household.name = household_name
	household.satisfaction = PopulationManager.START_SATISFACTION
	society.treasury.open_account("house_%d" % household.id, 0)
	society.households[household.id] = household
	return household


func move_to_new_house(society: PopulationManager, person: PersonData, household_name: String) -> HouseholdData:
	var household := new_household(society, household_name)
	var old: HouseholdData = society.households.get(person.household_id)
	if old != null:
		old.member_ids.erase(person.id)
	person.household_id = household.id
	household.member_ids.append(person.id)
	return household


func generation_of(society: PopulationManager, person: PersonData) -> int:
	var depth := 0
	var current: PersonData = person
	var guard := 0
	while current != null and guard < 200:
		guard += 1
		var parent_id := current.father_id if current.father_id >= 0 else current.mother_id
		if parent_id < 0 or not society.persons.has(parent_id):
			break
		current = society.persons[parent_id]
		depth += 1
	return depth


func auto_assign_jobs(society: PopulationManager) -> void:
	var adults: Array[PersonData] = []
	for person in society.persons.values():
		if person.alive and not person.departed and person.age >= PopulationManager.ADULT_AGE:
			adults.append(person)
		elif person.alive and person.job_id != &"":
			society.assign_job(person.id, &"")
	for role in [&"builder", &"guard"]:
		if not society.has_worker(role):
			var best: PersonData = null
			var best_score := -1.0
			for adult in adults:
				if adult.job_id == &"" or adult.job_id == &"farmer":
					var score := SocietyRules.aptitude(adult, society.jobs[role])
					if adult.job_id == &"":
						score += 0.3
					if score > best_score:
						best_score = score
						best = adult
			if best != null:
				society.assign_job(best.id, role)
	for household in society.households.values():
		var members := society.living_members(household)
		var has_farmer := false
		for member in members:
			if member.job_id == &"farmer":
				has_farmer = true
		if has_farmer:
			continue
		var best: PersonData = null
		var best_apt := -1.0
		for member in members:
			if not member.is_adult():
				continue
			if member.job_id == &"" or member.job_id == &"woodcutter" or member.job_id == &"quarryman":
				var apt := SocietyRules.aptitude(member, society.jobs[&"farmer"])
				if apt > best_apt:
					best_apt = apt
					best = member
		if best != null:
			society.assign_job(best.id, &"farmer")
	for role in [&"woodcutter", &"quarryman"]:
		if not society.has_worker(role):
			var best: PersonData = null
			var best_apt := -1.0
			for adult in adults:
				if adult.job_id == &"":
					var apt := SocietyRules.aptitude(adult, society.jobs[role])
					if apt > best_apt:
						best_apt = apt
						best = adult
			if best != null:
				society.assign_job(best.id, role)
	for adult in adults:
		if adult.job_id == &"":
			society.assign_job(adult.id, &"farmer")


func auto_partner(society: PopulationManager) -> void:
	var singles: Array[PersonData] = []
	for person in society.persons.values():
		if person.alive and not person.departed and person.age >= PopulationManager.ADULT_AGE and person.partner_id < 0:
			singles.append(person)
	singles.sort_custom(func(a: PersonData, b: PersonData) -> bool: return a.id < b.id)
	for a in singles:
		if a.partner_id >= 0:
			continue
		for b in singles:
			if b.id == a.id or b.partner_id >= 0 or a.sex == b.sex:
				continue
			var result := society.propose_partnership(a.id, b.id)
			if not bool(result["accepted"]):
				continue
			var house_id := society.build_new_house()
			if house_id >= 0:
				society.leave_parent_home(a.id, house_id)
				society.leave_parent_home(b.id, house_id)
			else:
				var moved := false
				for household in society.households.values():
					if household.id == a.household_id or household.id == b.household_id:
						continue
					if household.member_ids.size() + 2 <= household.capacity():
						society.leave_parent_home(a.id, household.id)
						society.leave_parent_home(b.id, household.id)
						moved = true
						break
				if not moved and society.households.has(a.household_id):
					var target: HouseholdData = society.households[a.household_id]
					if target.member_ids.size() + 1 <= target.capacity():
						society.leave_parent_home(b.id, target.id)
			break


# ------------------------------------------------------------------ invariants

func check_invariants(society: PopulationManager, label: String) -> void:
	## Family System §15 invariants: identities, tree, partnerships, birth limit, household
	## membership, orphan care, closed households, ledger and accounts.
	var ids_ok := true
	for key in society.persons:
		if int((society.persons[key] as PersonData).id) != int(key):
			ids_ok = false
	var seen_households: Dictionary = {}
	for household_id in society.households:
		if seen_households.has(household_id):
			ids_ok = false
		seen_households[household_id] = true
	check(ids_ok, "%s: person and household ids unique and consistent" % label)
	var tree_ok := true
	var partner_ok := true
	var relation_ok := true
	var care_ok := true
	var age_work_ok := true
	for person in society.persons.values():
		if person.father_id == person.id or person.mother_id == person.id:
			tree_ok = false
		for parent_id in [person.father_id, person.mother_id]:
			if parent_id >= 0:
				if not society.persons.has(parent_id):
					tree_ok = false
				else:
					var parent: PersonData = society.persons[parent_id]
					if person.id != parent.id and not (parent.father_id == person.id or parent.mother_id == person.id):
						var found := false
						for child in society.children_of(parent.id):
							if child.id == person.id:
								found = true
								break
						if not found:
							tree_ok = false
		if person.alive and not person.departed:
			if person.partner_id >= 0:
				if not society.persons.has(person.partner_id):
					partner_ok = false
				else:
					var partner: PersonData = society.persons[person.partner_id]
					if partner.partner_id != person.id or not partner.alive:
						partner_ok = false
					if person.age < PopulationManager.ADULT_AGE:
						relation_ok = false
					if society.are_close_relatives(person, partner):
						relation_ok = false
			if person.job_id != &"" and person.age < PopulationManager.MIN_WORK_AGE:
				age_work_ok = false
	check(tree_ok, "%s: parent links valid and bidirectional" % label)
	check(partner_ok, "%s: partner links mutual between living adults" % label)
	check(relation_ok, "%s: partners are adults and not close relatives" % label)
	check(age_work_ok, "%s: children under 14 hold no job" % label)
	var births_ok := true
	var couple_counts: Dictionary = {}
	for person in society.persons.values():
		if person.father_id >= 0 and person.mother_id >= 0:
			var key := "%d_%d" % [person.father_id, person.mother_id]
			couple_counts[key] = int(couple_counts.get(key, 0)) + 1
	for key in couple_counts:
		if int(couple_counts[key]) > PopulationManager.MAX_BIRTHS_PER_COUPLE:
			births_ok = false
	check(births_ok, "%s: no couple exceeds 6 children" % label)
	var household_ok := true
	var stock_ok := true
	for person in society.persons.values():
		if person.alive and not person.departed:
			if not society.households.has(person.household_id):
				household_ok = false
			else:
				var household: HouseholdData = society.households[person.household_id]
				if not household.member_ids.has(person.id):
					household_ok = false
		else:
			for household in society.households.values():
				if household.member_ids.has(person.id):
					household_ok = false
	for household in society.households.values():
		for member_id in household.member_ids:
			if not society.persons.has(member_id):
				household_ok = false
			else:
				var member: PersonData = society.persons[member_id]
				if member.household_id != household.id or not member.alive or member.departed:
					household_ok = false
		for good in household.stock:
			if float(household.stock[good]) < -0.0001:
				stock_ok = false
		if household.satisfaction < 0.0 or household.satisfaction > 100.0:
			stock_ok = false
		var living := society.living_members(household)
		var has_adult := false
		for member in living:
			if member.is_adult():
				has_adult = true
		if not living.is_empty() and not has_adult:
			if not household.orphaned or household.guardian_kind == "":
				care_ok = false
	check(household_ok, "%s: every resident belongs to exactly one active household" % label)
	check(care_ok, "%s: orphaned minors have a guardian arrangement" % label)
	check(stock_ok, "%s: household stocks non-negative and satisfaction in 0-100" % label)
	var closed_ok := true
	for household_id in society.closed_household_ids:
		if society.households.has(household_id):
			closed_ok = false
		if society.treasury.balance("house_%d" % household_id) != 0:
			closed_ok = false
		if society.loans.has(household_id) and int(society.loans[household_id].get("principal", 0)) > 0:
			closed_ok = false
	check(closed_ok, "%s: closed households have no residents, assets or open loans" % label)
	var ledger_ok := true
	for entry in society.treasury.ledger:
		if int(entry["amount"]) <= 0 or str(entry["reason"]) == "":
			ledger_ok = false
	for account_id in society.treasury.accounts:
		if account_id != "trader" and society.treasury.balance(account_id) < 0:
			ledger_ok = false
	for household_id in society.loans:
		if int(society.loans[household_id].get("principal", 0)) < 0:
			ledger_ok = false
	check(ledger_ok, "%s: ledger entries positive with reasons; no negative accounts or loans" % label)


# ------------------------------------------------------------------ 1. life stages and apprenticeship

func test_life_stages_and_apprenticeship() -> void:
	check(SocietyRules.age_factor(0) == 0.0 and SocietyRules.age_factor(13) == 0.0, "children 0-13 produce nothing")
	check(approx(SocietyRules.age_factor(14), 0.5) and approx(SocietyRules.age_factor(17), 0.5),
		"youths 14-17 work as apprentices at 0.5 output")
	check(approx(SocietyRules.age_factor(18), 1.0) and approx(SocietyRules.age_factor(54), 1.0),
		"adults 18-54 work at full output")
	check(approx(SocietyRules.age_factor(55), 0.7) and approx(SocietyRules.age_factor(80), 0.7),
		"elders 55+ work at 0.7 output")
	var society := make_society(21, true)
	set_all_average(society)
	var kid13 := add_person(society, PersonData.Sex.MALE, 13, 50.0, -1, -1, 1)
	var youth14 := add_person(society, PersonData.Sex.MALE, 14, 50.0, -1, -1, 1)
	check(not society.assign_job(kid13.id, &"farmer"), "a 13-year-old cannot take a job")
	check(society.assign_job(youth14.id, &"farmer"), "a 14-year-old can work as an apprentice")
	var job: JobDefinition = society.jobs[&"farmer"]
	var adult: PersonData = society.persons[1]
	society.assign_job(adult.id, &"farmer")
	var adult_output := SocietyRules.job_output(adult, job, 70.0)
	var youth_output := SocietyRules.job_output(youth14, job, 70.0)
	check(approx(youth_output, adult_output * 0.5),
		"the apprentice produces half of an adult (%.2f vs %.2f)" % [youth_output, adult_output])
	youth14.age = 18
	check(approx(SocietyRules.job_output(youth14, job, 70.0), adult_output),
		"at 18 the same worker produces full adult output")
	adult.age = 60
	check(approx(SocietyRules.job_output(adult, job, 70.0), adult_output * 0.7),
		"at 55+ the same worker produces 0.7 output")
	# Aging: every living person ages one year per season.
	var ages_before: Dictionary = {}
	for person in society.persons.values():
		ages_before[person.id] = person.age
	society.process_season("SPRING", 1)
	var aged_ok := true
	for person in society.persons.values():
		if person.alive and person.age != int(ages_before[person.id]) + 1:
			aged_ok = false
	check(aged_ok, "every living person ages one year per season")
	society.free()


# ------------------------------------------------------------------ 2. new households take 20% of family savings

func test_starting_support() -> void:
	var society := make_society(22, true)
	set_all_average(society)
	assign_table_jobs(society)
	var household: HouseholdData = society.households[1]
	var child := add_person(society, PersonData.Sex.MALE, 19, 50.0, society.persons[1].id, society.persons[2].id, 1)
	var new_house_id := society.build_new_house()
	check(new_house_id > 0, "a new house is built for the young adult")
	# Family savings and reserves before the child moves out (set after the house purchase).
	household.stock = {"food": 60.0, "wood": 40.0, "stone": 10.0}
	check(society.treasury.transfer("treasury", "house_1", 10000, "test_grant"), "grant 100.00 to family 1")
	var coins_before := society.treasury.balance("house_1")
	var gift := coins_before / 5
	check(gift >= 2000, "the family holds at least the 100.00 grant before the child leaves (%d)" % coins_before)
	var village_before := society.treasury.total_village_coins()
	check(society.leave_parent_home(child.id, new_house_id), "the adult child leaves the family home")
	var new_house: HouseholdData = society.households[new_house_id]
	check(society.treasury.balance("house_%d" % new_house_id) == gift, "the new household takes 20%% of the family coins (%d)" % gift)
	check(society.treasury.balance("house_1") == coins_before - gift, "the family keeps 80%% of its coins (%d)" % (coins_before - gift))
	check(approx(float(new_house.stock["food"]), 12.0) and approx(float(new_house.stock["wood"]), 8.0),
		"20% of food and wood move with the child (12 food, 8 wood)")
	check(approx(float(household.stock["food"]), 48.0) and approx(float(household.stock["wood"]), 32.0),
		"the family keeps 80% of its stock (48 food, 32 wood)")
	check(approx(float(new_house.stock.get("stone", 0.0)), 0.0) and approx(float(household.stock["stone"]), 10.0),
		"stone stays with the family")
	check(str(society.treasury.ledger[-1]["reason"]) == "starting_support"
		and int(society.treasury.ledger[-1]["amount"]) == gift, "the gift is logged as starting_support (%d)" % gift)
	check(society.treasury.total_village_coins() == village_before, "starting support moves coins, it creates none")
	society.free()


# ------------------------------------------------------------------ 3. death chance

func test_death_chance() -> void:
	var society := make_society(23, true)
	set_all_average(society)
	var elder: PersonData = society.persons[1]
	elder.age = 54
	check(society.death_chance(elder, "SPRING") == 0.0, "nobody dies of old age before 55")
	elder.age = 55
	check(approx(society.death_chance(elder, "SPRING"), 0.01), "age 55: 1% per season")
	elder.age = 65
	check(approx(society.death_chance(elder, "SPRING"), 0.11), "age 65: 11% per season")
	elder.age = 80
	check(approx(society.death_chance(elder, "SPRING"), 0.26), "age 80: 26% per season")
	elder.age = 70
	check(approx(society.death_chance(elder, "SPRING"), 0.16), "age 70: 16% per season")
	var hunger := {1: {"food": true, "wood": false}}
	check(approx(society.death_chance(elder, "SPRING", hunger), 0.21), "hunger adds 5%")
	var winter_cold := {1: {"food": false, "wood": true}}
	check(approx(society.death_chance(elder, "SPRING", winter_cold), 0.16), "a wood shortage in spring adds nothing")
	check(approx(society.death_chance(elder, "WINTER", winter_cold), 0.21), "winter cold adds 5%")
	society.has_healer = true
	check(approx(society.death_chance(elder, "SPRING"), 0.14), "a healer lowers the chance by 2%")
	elder.health = 50.0
	check(approx(society.death_chance(elder, "SPRING"), 0.20), "poor health (50) adds 6%")
	society.has_healer = false
	var hunger_and_cold := {1: {"food": true, "wood": true}}
	check(approx(society.death_chance(elder, "WINTER", hunger_and_cold), 0.32),
		"age 70 + hunger + winter cold + poor health = 32%")
	check(society.death_chance(elder, "WINTER", hunger_and_cold) <= 1.0, "death chance stays in 0-1")
	society.free()


# ------------------------------------------------------------------ 4. inheritance keeps every hundredth

func test_inheritance_keeps_every_hundredth() -> void:
	# 1. Awkward estate among four heirs (sons and daughters alike).
	var society := make_society(24, true)
	set_all_average(society)
	var father: PersonData = society.persons[1]
	var mother: PersonData = society.persons[2]
	var son1 := add_person(society, PersonData.Sex.MALE, 24, 50.0, father.id, mother.id, 1)
	var son2 := add_person(society, PersonData.Sex.MALE, 22, 50.0, father.id, mother.id, 1)
	var daughter := add_person(society, PersonData.Sex.FEMALE, 20, 50.0, father.id, mother.id, 1)
	var minor := add_person(society, PersonData.Sex.FEMALE, 9, 50.0, father.id, mother.id, 1)
	var h1 := move_to_new_house(society, son1, "Son 1 House")
	var h2 := move_to_new_house(society, son2, "Son 2 House")
	var h3 := move_to_new_house(society, daughter, "Daughter House")
	society.treasury.transfer("treasury", "house_1", 10001, "test_grant")
	society.households[1].stock = {"food": 60.0, "wood": 20.0, "stone": 0.0}
	var village_before := society.treasury.total_village_coins()
	var summary: Dictionary = {}
	society._kill_person(father, summary)
	check(society.treasury.balance("house_1") == 10001, "the surviving partner keeps every hundredth")
	summary = {}
	society._kill_person(mother, summary)
	check(int(summary.get("inheritances", 0)) == 10001, "the whole estate is distributed (100.01)")
	check(society.treasury.balance("house_%d" % h1.id) == 2501, "the oldest child (lowest id) gets the leftover hundredth (25.01)")
	check(society.treasury.balance("house_%d" % h2.id) == 2500 and society.treasury.balance("house_%d" % h3.id) == 2500,
		"sons and daughter receive equal shares (25.00 each)")
	check(society.treasury.balance("house_1") == 2500, "the minor's share stays in the family home (25.00)")
	var transfers := 0
	var ledger_total := 0
	for entry in society.treasury.ledger:
		if str(entry["reason"]) == "inheritance":
			transfers += 1
			ledger_total += int(entry["amount"])
	check(transfers == 3 and ledger_total == 7501, "three ledger transfers carry the non-resident shares (75.01)")
	check(ledger_total + society.treasury.balance("house_1") == 10001, "ledger shares plus the minor's home share equal the estate exactly")
	check(society.treasury.total_village_coins() == village_before, "inheritance creates no money")
	check(society.households[1].orphaned and society.households[1].guardian_kind == "relative"
		and society.households[1].guardian_id == son1.id, "the orphaned minor stays home under the adult sibling guardian")
	check(approx(float(society.households[1].stock["food"]), 60.0) and approx(float(society.households[1].stock["wood"]), 20.0),
		"the food and wood stay in the home for the minor's support")
	society.free()

	# 2. Debts are paid before the split; the rest is inherited in equal shares.
	var debtor := make_society(25, true)
	set_all_average(debtor)
	var d_father: PersonData = debtor.persons[5]
	var d_mother: PersonData = debtor.persons[6]
	var d_child := add_person(debtor, PersonData.Sex.MALE, 21, 50.0, d_father.id, d_mother.id, 3)
	var d_minor := add_person(debtor, PersonData.Sex.FEMALE, 8, 50.0, d_father.id, d_mother.id, 3)
	var d_house := move_to_new_house(debtor, d_child, "Debtor Son House")
	check(debtor.lend_to_household(3, 3000), "family 3 borrows 30.00")
	check(debtor.treasury.transfer("treasury", "house_3", 10000, "test_grant"), "family 3 holds 130.00")
	var d_summary: Dictionary = {}
	debtor._kill_person(d_father, d_summary)
	d_summary = {}
	debtor._kill_person(d_mother, d_summary)
	check(debtor.loan_principal(3) == 0, "the 30.00 debt is paid from the estate first")
	check(int(d_summary.get("inheritances", 0)) == 10000, "the remaining 100.00 is distributed")
	check(debtor.treasury.balance("house_%d" % d_house.id) == 5000 and debtor.treasury.balance("house_3") == 5000,
		"each heir receives 50.00 (one at home for the minor)")
	check(d_minor.alive and debtor.households.has(3), "the minor keeps the family home")
	debtor.free()

	# 3. Debt beyond the assets: the estate pays what it can, the rest is written off, never inherited.
	var poor := make_society(26, true)
	set_all_average(poor)
	var p_father: PersonData = poor.persons[3]
	var p_mother: PersonData = poor.persons[4]
	var p_child := add_person(poor, PersonData.Sex.FEMALE, 23, 50.0, p_father.id, p_mother.id, 2)
	var p_house := move_to_new_house(poor, p_child, "Poor Daughter House")
	check(poor.lend_to_household(2, 5000) and poor.treasury.transfer("house_2", "house_1", 4000, "test_spend"),
		"family 2 borrows 50.00 and holds 10.00")
	var p_summary: Dictionary = {}
	poor._kill_person(p_father, p_summary)
	p_summary = {}
	poor._kill_person(p_mother, p_summary)
	check(int(p_summary.get("inheritances", 0)) == 0, "nothing is inherited from a debt-bound estate")
	check(poor.treasury.balance("house_%d" % p_house.id) == 0, "the heir inherits no debt and no coins")
	check(not poor.households.has(2) and not poor.loans.has(2), "the household closes and the unpaid debt is written off")
	check(int(p_summary.get("debts_written_off", 0)) == 1, "the write-off is recorded")
	check(poor.treasury.balance("house_2") == 0, "the closed household keeps nothing")
	poor.free()

	# 4. Food and wood are inherited when no resident stays in the home; no heirs -> treasury.
	var farmer := make_society(27, true)
	set_all_average(farmer)
	var f_father: PersonData = farmer.persons[7]
	var f_mother: PersonData = farmer.persons[8]
	var f_child := add_person(farmer, PersonData.Sex.MALE, 22, 50.0, f_father.id, f_mother.id, 4)
	var f_house := move_to_new_house(farmer, f_child, "Farmer Son House")
	farmer.treasury.transfer("treasury", "house_4", 3000, "test_grant")
	farmer.households[4].stock = {"food": 60.0, "wood": 20.0, "stone": 0.0}
	var f_summary: Dictionary = {}
	farmer._kill_person(f_father, f_summary)
	f_summary = {}
	farmer._kill_person(f_mother, f_summary)
	check(approx(float(f_house.stock["food"]), 60.0) and approx(float(f_house.stock["wood"]), 20.0),
		"the sole heir inherits the 60 food and 20 wood of the empty home")
	check(not farmer.households.has(4), "the empty family home closes after the stock moved to the heir")
	check(farmer.treasury.balance("house_%d" % f_house.id) == 3000, "the sole heir also inherits the 30.00")
	# No heirs: the estate goes to the treasury and the household closes.
	var lonely := make_society(28, true)
	set_all_average(lonely)
	lonely.treasury.transfer("treasury", "house_1", 5000, "test_grant")
	var l_summary: Dictionary = {}
	lonely._kill_person(lonely.persons[1], l_summary)
	l_summary = {}
	lonely._kill_person(lonely.persons[2], l_summary)
	check(int(l_summary.get("inheritance_to_treasury", 0)) == 5000, "no heirs: the treasury receives the estate (50.00)")
	check(not lonely.households.has(1) and lonely.treasury.balance("house_1") == 0, "the childless household closes with no assets")
	check(lonely.vacant_houses.has(1), "its house becomes vacant")
	lonely.free()
	farmer.free()


# ------------------------------------------------------------------ 5. kinship and newcomers

func test_kinship_and_newcomers() -> void:
	var society := make_society(29, true)
	set_all_average(society)
	var grandpa := add_person(society, PersonData.Sex.MALE, 85, 50.0)
	var parent_one := add_person(society, PersonData.Sex.MALE, 60, 50.0, grandpa.id, -1)
	var parent_two := add_person(society, PersonData.Sex.FEMALE, 55, 50.0, grandpa.id, -1)
	var child_one := add_person(society, PersonData.Sex.MALE, 25, 50.0, parent_one.id, -1)
	var child_two := add_person(society, PersonData.Sex.FEMALE, 24, 50.0, -1, parent_two.id)
	var sibling := add_person(society, PersonData.Sex.MALE, 22, 50.0, parent_one.id, -1)
	check(society.are_close_relatives(parent_one, child_one), "parent and child are close kin")
	check(society.are_close_relatives(child_one, sibling), "siblings are close kin")
	check(society.are_close_relatives(child_one, child_two), "first cousins are close kin")
	check(not society.are_close_relatives(child_one, society.persons[7]), "unrelated people may partner")
	check(not bool(society.propose_partnership(child_one.id, child_two.id)["accepted"]), "first cousins cannot partner")
	# Newcomers: only when a house is vacant and average satisfaction is 60 or more.
	for household in society.households.values():
		household.satisfaction = 50.0
	society.vacant_houses.append(1)
	var summary: Dictionary = {}
	for attempt in 10:
		society._arrivals(summary)
	check(int(summary.get("arrivals", 0)) == 0 and society.vacant_houses.size() == 1,
		"no newcomer arrives while average satisfaction is below 60")
	for household in society.households.values():
		household.satisfaction = 70.0
	var households_before := society.households.size()
	for attempt in 30:
		society._arrivals(summary)
		if int(summary.get("arrivals", 0)) > 0:
			break
	check(int(summary.get("arrivals", 0)) == 1, "a newcomer family arrives in the vacant house within 30 seasons")
	check(society.vacant_houses.is_empty() and society.households.size() == households_before + 1,
		"the vacant house is occupied by the newcomers")
	var newcomer: HouseholdData = society.households[society.next_household_id - 1]
	check(newcomer.name.begins_with("Newcomers") and newcomer.house_level == 1, "the newcomer household is named and keeps the house level")
	check(newcomer.member_ids.size() == 2, "the newcomer family has two adults")
	var husband: PersonData = society.persons[newcomer.member_ids[0]]
	var wife: PersonData = society.persons[newcomer.member_ids[1]]
	check(husband.age >= 18 and husband.age <= 30 and wife.age >= 18 and wife.age <= 30,
		"newcomers are 18-30 years old")
	check(husband.partner_id == wife.id and wife.partner_id == husband.id, "the newcomers are partners")
	check(approx(float(newcomer.stock["food"]), PopulationManager.START_FOOD)
		and approx(float(newcomer.stock["wood"]), PopulationManager.START_WOOD), "the newcomers bring the starting stock (30 food, 8 wood)")
	society.free()


# ------------------------------------------------------------------ 6. the S5 gate: 200 seasons

func normalized_state(society: PopulationManager) -> String:
	var data: Dictionary = society.to_dict()
	data.erase("current_phase")
	for person in data.get("persons", []):
		(person as Dictionary).erase("current_activity")
	return JSON.stringify(data)


func test_gate_200_seasons() -> void:
	var t0 := Time.get_ticks_msec()
	var society := make_society(11, true)
	set_all_average(society)
	assign_table_jobs(society)
	var max_depth := 0
	var max_population := 0
	var births := 0
	var deaths := 0
	var arrivals := 0
	var inheritances := 0
	var inheritance_seasons := 0
	var closed := 0
	var conservation_ok := true
	var inheritance_ledger_ok := true
	var stocks_ok := true
	var full_invariants_ok := true
	var snapshot_text := ""
	var seasons_run := 0
	var copy: PopulationManager = null
	var continuation_ok := true
	for step in 200:
		var season: String = SEASONS[step % 4]
		var year := 1 + step / 4
		var village_before := society.treasury.total_village_coins()
		var trader_before := society.treasury.balance("trader")
		var ledger_before := society.treasury.ledger.size()
		var summary := society.process_season(season, year)
		seasons_run += 1
		# Coins change only through the trader (family trades, taxes, fees, wages and
		# inheritance are internal transfers).
		var village_delta := society.treasury.total_village_coins() - village_before
		var trader_delta := society.treasury.balance("trader") - trader_before
		if village_delta != -trader_delta:
			conservation_ok = false
		# Every hundredth of an inheritance is carried by a ledger transfer or stays in the home.
		var ledger_inheritance := 0
		var ledger_treasury := 0
		for index in range(ledger_before, society.treasury.ledger.size()):
			var entry: Dictionary = society.treasury.ledger[index]
			if str(entry["reason"]) == "inheritance":
				ledger_inheritance += int(entry["amount"])
			elif str(entry["reason"]) == "inheritance_treasury":
				ledger_treasury += int(entry["amount"])
		if ledger_inheritance != int(summary.get("inheritances", 0)):
			inheritance_ledger_ok = false
		if ledger_treasury != int(summary.get("inheritance_to_treasury", 0)):
			inheritance_ledger_ok = false
		for household in society.households.values():
			for good in household.stock:
				if float(household.stock[good]) < -0.0001:
					stocks_ok = false
		births += int(summary.get("births", 0))
		deaths += int(summary.get("deaths", 0))
		arrivals += int(summary.get("arrivals", 0))
		closed += int(summary.get("closed_households", 0))
		inheritances += int(summary.get("inheritances", 0))
		if int(summary.get("inheritances", 0)) + int(summary.get("inheritance_to_treasury", 0)) > 0:
			inheritance_seasons += 1
		auto_assign_jobs(society)
		auto_partner(society)
		max_population = maxi(max_population, society.population())
		for person in society.persons.values():
			max_depth = maxi(max_depth, generation_of(society, person))
		if (step + 1) % 10 == 0:
			var before := failures
			check_invariants(society, "season %d" % (step + 1))
			if failures > before:
				full_invariants_ok = false
		if step == 149:
			snapshot_text = JSON.stringify(society.to_dict())
			copy = make_society(999, true)
			copy.from_dict(JSON.parse_string(snapshot_text))
		elif step >= 150 and copy != null:
			# The reloaded copy plays the same seasons as the original: every summary matches.
			var copy_summary := copy.process_season(season, year)
			auto_assign_jobs(copy)
			auto_partner(copy)
			for key in ["treasury", "household_coins", "population", "births", "deaths", "arrivals",
					"inheritances", "inheritance_to_treasury", "fees", "tax", "wages", "closed_households"]:
				if str(summary.get(key, null)) != str(copy_summary.get(key, null)):
					continuation_ok = false
	check(seasons_run == 200, "200 seasons were simulated")
	check(conservation_ok, "every season: village coins change only through the trader (200 seasons)")
	check(inheritance_ledger_ok, "every season: inheritance ledger transfers equal the inheritance summary")
	check(stocks_ok, "every season: household stocks stay non-negative")
	check(full_invariants_ok, "invariants hold every 10 seasons across the 200-season run")
	check(max_depth >= 4, "four or more generations exist (max depth %d)" % max_depth)
	check(max_population >= 12, "population grew well beyond the founders (peak %d)" % max_population)
	check(births > 0 and deaths > 0, "the run had births (%d) and deaths (%d)" % [births, deaths])
	check(arrivals > 0, "newcomer families settled in vacant houses (%d)" % arrivals)
	check(closed > 0, "households closed and freed their houses (%d)" % closed)
	check(inheritances > 0 and inheritance_seasons > 0,
		"estates were inherited during the run (%d hundredths in %d seasons)" % [inheritances, inheritance_seasons])
	check(society.population() >= 1, "the village is still inhabited after 200 seasons (%d alive)" % society.population())
	check_invariants(society, "200-season run")
	# Save at season 150 and finish 200 on both sides: every summary and the end state match.
	check(snapshot_text != "" and copy != null, "snapshot taken and reloaded at season 150")
	check(continuation_ok, "a save loaded at season 150 finishes the 200-season run with identical summaries")
	check(copy.population() == society.population() and copy.households.size() == society.households.size()
		and copy.treasury.accounts == society.treasury.accounts and copy.closed_household_ids == society.closed_household_ids,
		"the reloaded run ends with the same population, households, accounts and closed households")
	check(copy.persons.size() == society.persons.size() and copy.families.size() == society.families.size(),
		"the reloaded run keeps the same family tree size")
	check_invariants(copy, "reloaded 200-season run")
	# Determinism: the same seed and the same auto-player give the same village.
	var first := make_society(31, true)
	var second := make_society(31, true)
	for twin in [first, second]:
		set_all_average(twin)
		assign_table_jobs(twin)
	var first_summaries: Array = []
	var second_summaries: Array = []
	for step in 40:
		var season: String = SEASONS[step % 4]
		var year := 1 + step / 4
		first_summaries.append(first.process_season(season, year))
		auto_assign_jobs(first)
		auto_partner(first)
		second_summaries.append(second.process_season(season, year))
		auto_assign_jobs(second)
		auto_partner(second)
	check(JSON.stringify(first_summaries) == JSON.stringify(second_summaries), "same seed: 40-season summaries identical")
	check(normalized_state(first) == normalized_state(second), "same seed: 40-season village state identical")
	var depth_counts: Dictionary = {}
	for person in society.persons.values():
		var depth := generation_of(society, person)
		depth_counts[depth] = int(depth_counts.get(depth, 0)) + 1
	print("INFO S5 gate: generations recorded ", depth_counts, " population=", society.population(),
		" households=", society.households.size(), " treasury=", society.treasury.balance("treasury"),
		" births=", births, " deaths=", deaths, " arrivals=", arrivals, " closed=", closed,
		" inheritances=", inheritances, " ms=", Time.get_ticks_msec() - t0)
	first.free()
	second.free()
	copy.free()
	society.free()


func _init() -> void:
	test_life_stages_and_apprenticeship()
	test_starting_support()
	test_death_chance()
	test_inheritance_keeps_every_hundredth()
	test_kinship_and_newcomers()
	test_gate_200_seasons()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
