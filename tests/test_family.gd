extends SceneTree
## Headless rule checks for M02: households, family, births, deaths, inheritance, loans, save/load.
## Run: godot --headless --path . --script res://tests/test_family.gd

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
		person.family_id = society.households[household_id].id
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


func test_aging_and_skill_growth() -> void:
	var society := make_society(4, true)
	set_all_average(society)
	assign_table_jobs(society)
	var before: Dictionary = {}
	for person in society.persons.values():
		before[person.id] = person.age
	society.process_season("SPRING", 1)
	var aged_ok := true
	for person in society.persons.values():
		if person.alive and person.age != int(before[person.id]) + 1:
			aged_ok = false
	check(aged_ok, "every living person ages one year per season")
	var worker: PersonData = society.persons[1]
	check(absf(float(worker.skills.get(&"woodcutter", 0.0)) - 4.0) < 0.001,
		"job skill grows by 2 + intellect/25 (got %.2f)" % float(worker.skills.get(&"woodcutter", 0.0)))


func test_conception_conditions() -> void:
	check(PopulationManager.CONCEPTION_CHANCE == 0.15, "conception chance is 15% per season")
	check(PopulationManager.MAX_BIRTHS_PER_COUPLE == 6, "max 6 births per couple")
	var society := make_society(1, false)
	set_all_average(society)
	var woman: PersonData = society.persons[2]
	var household: HouseholdData = society.households[1]
	household.stock = {"food": 100.0, "wood": 50.0, "stone": 0.0}
	household.satisfaction = 70.0
	check(society.can_conceive(woman), "eligible couple can conceive")
	woman.age = 41
	check(not society.can_conceive(woman), "age 41 cannot conceive")
	woman.age = 25
	household.satisfaction = 39.0
	check(not society.can_conceive(woman), "satisfaction below 40 blocks conception")
	household.satisfaction = 70.0
	household.stock["food"] = 10.0
	check(not society.can_conceive(woman), "less than one season of food blocks conception")
	household.stock["food"] = 100.0
	var children: Array[PersonData] = []
	for i in 6:
		children.append(add_person(society, PersonData.Sex.MALE, 2, 50.0,
			woman.partner_id, woman.id, 1))
	check(society.couple_births(woman.partner_id, woman.id) == 6, "six births recorded")
	check(not society.can_conceive(woman), "max 6 births blocks conception")
	# Dead children still count toward the limit.
	for child in children:
		child.alive = false
		household.member_ids.erase(child.id)
	check(not society.can_conceive(woman), "deceased children still count toward the limit")
	# House capacity: couple plus 3 children fills a level 1 house (capacity 5).
	var fresh := make_society(2, false)
	set_all_average(fresh)
	var fresh_woman: PersonData = fresh.persons[2]
	var fresh_house: HouseholdData = fresh.households[1]
	fresh_house.stock = {"food": 100.0, "wood": 50.0, "stone": 0.0}
	for i in 3:
		add_person(fresh, PersonData.Sex.MALE, 2, 50.0, fresh_woman.partner_id, fresh_woman.id, 1)
	check(fresh_house.member_ids.size() == 5, "house level 1 holds 5 residents")
	check(not fresh.can_conceive(fresh_woman), "full house blocks conception")


func test_birth_and_inheritance_formula() -> void:
	var society := make_society(9, false)
	set_all_average(society)
	assign_table_jobs(society)
	var mother: PersonData = society.persons[2]
	var father: PersonData = society.persons[1]
	mother.attributes["religiousness"] = 60
	father.attributes["religiousness"] = 40
	# Block other conceptions/deaths so this birth is deterministic.
	for person in society.persons.values():
		if person.id != mother.id and person.sex == PersonData.Sex.FEMALE:
			person.age = 45
	mother.pregnant = true
	var household: HouseholdData = society.households[1]
	var ages_before: Dictionary = {}
	for person in society.persons.values():
		ages_before[person.id] = person.age
	var summary := society.process_season("SPRING", 1)
	check(int(summary.get("births", 0)) == 1, "one birth recorded")
	check(not mother.pregnant, "pregnancy clears after the birth")
	var child: PersonData = null
	for person in society.persons.values():
		if person.mother_id == mother.id and person.father_id == father.id:
			child = person
			break
	check(child != null, "child registered with both parents")
	if child == null:
		return
	check(child.age == 0, "newborn starts at age 0")
	check(child.household_id == household.id and household.member_ids.has(child.id), "newborn joins the family household")
	check(child.job_id == &"", "newborn has no job")
	check(int(child.attributes["literacy"]) == 0 and int(child.attributes["knowledge"]) == 0, "newborn starts with zero literacy and knowledge")
	var same := mother.attr("religiousness")
	var other := father.attr("religiousness")
	if child.sex == PersonData.Sex.MALE:
		same = father.attr("religiousness")
		other = mother.attr("religiousness")
	var expected_rel := 0.6 * same + 0.4 * other + (5.0 if child.sex == PersonData.Sex.FEMALE else 0.0)
	check(absf(child.attr("religiousness") - expected_rel) <= 10.5,
		"religiousness follows 0.6/0.4 parents +/-10 (+5 girls), got %.0f vs %.1f" % [child.attr("religiousness"), expected_rel])
	var all_in_range := true
	for key in SocietyRules.BORN_WITH:
		var value := int(child.attributes[key])
		if value < 1 or value > 100:
			all_in_range = false
	check(all_in_range, "born-with attributes clamped to 1-100")
	# Pregnancy halves output.
	var worker: PersonData = society.persons[1]
	var job: JobDefinition = society.jobs[&"woodcutter"]
	var normal := SocietyRules.job_output(worker, job, 70.0)
	worker.pregnant = true
	var halved := SocietyRules.job_output(worker, job, 70.0)
	check(absf(halved - normal * 0.5) < 0.001, "pregnancy halves output")
	worker.pregnant = false
	# The child generation is recorded for the family tree.
	var generations_ok := generation_of(society, child) == 1
	check(generations_ok, "child is generation 1 below the founders")


func test_partnership_rules() -> void:
	var society := make_society(1, false)
	set_all_average(society)
	var a := add_person(society, PersonData.Sex.MALE, 25, 50.0)
	var b := add_person(society, PersonData.Sex.FEMALE, 25, 50.0)
	var result := society.propose_partnership(a.id, b.id)
	check(bool(result["accepted"]), "unrelated adults are accepted")
	check(a.partner_id == b.id and b.partner_id == a.id, "partner links are mutual")
	check(a.family_id == b.family_id and a.family_id >= 0, "new family id shared by the couple")
	check(not bool(society.propose_partnership(a.id, b.id)["accepted"]), "already partnered is refused")
	var c := add_person(society, PersonData.Sex.MALE, 25, 50.0)
	var d := add_person(society, PersonData.Sex.FEMALE, 25, 50.0)
	check(str(society.propose_partnership(c.id, d.id)["reason"]) == "same sex" or bool(society.propose_partnership(c.id, d.id)["accepted"]) == false, "same-sex proposal refused")
	var minor := add_person(society, PersonData.Sex.FEMALE, 17, 50.0)
	check(not bool(society.propose_partnership(c.id, minor.id)["accepted"]), "under-18 proposal refused")
	var devout := add_person(society, PersonData.Sex.FEMALE, 25, 90.0)
	var secular := add_person(society, PersonData.Sex.MALE, 25, 10.0)
	check(not bool(society.propose_partnership(secular.id, devout.id)["accepted"]), "religiousness gap over 70 refused")
	var moderate := add_person(society, PersonData.Sex.FEMALE, 25, 70.0)
	check(bool(society.propose_partnership(secular.id, moderate.id)["accepted"]), "religiousness gap 60 accepted (with satisfaction cost)")
	# Close kin: parent-child, siblings and first cousins.
	var grandpa := add_person(society, PersonData.Sex.MALE, 85, 50.0)
	var parent_one := add_person(society, PersonData.Sex.MALE, 60, 50.0, grandpa.id, -1)
	var parent_two := add_person(society, PersonData.Sex.FEMALE, 55, 50.0, grandpa.id, -1)
	var child_one := add_person(society, PersonData.Sex.MALE, 25, 50.0, parent_one.id, -1)
	var child_two := add_person(society, PersonData.Sex.FEMALE, 24, 50.0, -1, parent_two.id)
	check(not bool(society.propose_partnership(child_one.id, child_two.id)["accepted"]), "first cousins refused")
	var daughter := add_person(society, PersonData.Sex.FEMALE, 25, 50.0, parent_one.id, -1)
	check(not bool(society.propose_partnership(parent_one.id, daughter.id)["accepted"]), "parent-child refused")
	var sibling := add_person(society, PersonData.Sex.MALE, 22, 50.0, parent_one.id, -1)
	check(not bool(society.propose_partnership(child_one.id, sibling.id)["accepted"]), "siblings refused")


func test_inheritance_and_orphans() -> void:
	var society := make_society(1, false)
	set_all_average(society)
	var father: PersonData = society.persons[1]
	var mother: PersonData = society.persons[2]
	var son := add_person(society, PersonData.Sex.MALE, 20, 50.0, father.id, mother.id, 1)
	var daughter := add_person(society, PersonData.Sex.FEMALE, 19, 50.0, father.id, mother.id, 1)
	var minor := add_person(society, PersonData.Sex.FEMALE, 10, 50.0, father.id, mother.id, 1)
	var son_house := move_to_new_house(society, son, "Son House")
	var daughter_house := move_to_new_house(society, daughter, "Daughter House")
	# Give the family 100 coins.
	society.treasury.transfer("treasury", "house_1", 10000, "test_grant")
	var summary: Dictionary = {}
	society._kill_person(father, summary)
	check(not father.alive, "father dies")
	check(society.treasury.balance("house_1") == 10000, "surviving partner keeps the money and the home")
	check(mother.partner_id == -1, "surviving partner is widowed")
	check(society.households.has(1), "household continues while a parent lives")
	summary = {}
	society._kill_person(mother, summary)
	check(not mother.alive, "mother dies")
	check(int(summary.get("inheritances", 0)) == 10000, "whole estate distributed")
	check(society.treasury.balance("house_%d" % son_house.id) == 3334, "oldest child (lowest id) gets the leftover hundredth (3334)")
	check(society.treasury.balance("house_%d" % daughter_house.id) == 3333, "daughter gets an equal share (3333)")
	check(society.treasury.balance("house_1") == 3333, "minor's share stays in the family home (3333)")
	check(society.households.has(1), "orphaned minors keep the family home")
	var orphan_house: HouseholdData = society.households[1]
	check(orphan_house.orphaned, "household marked orphaned")
	check(orphan_house.guardian_kind == "relative" and orphan_house.guardian_id == son.id, "adult sibling becomes relative guardian")
	check(orphan_house.member_ids == [minor.id], "minor remains the only resident")
	var ledger_has_inheritance := false
	for entry in society.treasury.ledger:
		if str(entry["reason"]) == "inheritance":
			ledger_has_inheritance = true
	check(ledger_has_inheritance, "inheritance transfers are recorded in the ledger")
	# No heirs: estate goes to the treasury and the household closes.
	var second_father: PersonData = society.persons[5]
	var second_mother: PersonData = society.persons[6]
	society.treasury.transfer("treasury", "house_3", 5000, "test_grant")
	society._kill_person(second_father, summary)
	check(society.treasury.balance("house_3") == 5000, "surviving partner keeps the estate")
	society._kill_person(second_mother, summary)
	check(not society.households.has(3), "household with no residents closes")
	check(society.treasury.balance("house_3") == 0, "closed household has no unprocessed assets")
	check(society.closed_household_ids.has(3), "closed household is recorded")
	check(society.vacant_houses.has(1), "empty house becomes vacant")
	check(int(summary.get("inheritance_to_treasury", 0)) == 5000, "no heirs -> treasury receives the estate")


func test_loans() -> void:
	var society := make_society(6, true)
	set_all_average(society)
	assign_table_jobs(society)
	check(society.lend_to_household(1, 1000), "treasury lends 10 coins")
	check(society.treasury.balance("house_1") == 1000 and society.loan_principal(1) == 1000, "loan credited and recorded")
	check(society.call_in_loan(1), "loan called in")
	check(society.loan_principal(1) == 0 and society.treasury.balance("house_1") == 0, "affordable loan repaid in full")
	check(society.lend_to_household(2, 5000), "second loan of 50 coins")
	society.treasury.transfer("house_2", "house_1", 4000, "test_spend")
	check(society.call_in_loan(2), "partial call-in with insufficient funds")
	check(society.loan_principal(2) == 4000, "unpaid debt stays (40 coins)")
	check(bool(society.loans[2]["recalled"]), "loan marked recalled")
	# Workers need their tools for full output (quarryman pickaxe, farmer hoe).
	society.assign_tool(3, society.grant_item(2, &"tool_pickaxe"))
	society.assign_tool(4, society.grant_item(2, &"tool_hoe"))
	var summary := society.process_season("SPRING", 1)
	check(int(summary.get("loan_repayments", 0)) == 2450, "half of income goes to repayment (24.5 coins)")
	check(society.loan_principal(2) == 1550, "remaining principal reduced (15.5 coins)")
	check(absf(society.households[2].satisfaction - 67.5) < 0.01, "recalled unpaid loan costs 15 satisfaction (got %.2f)" % society.households[2].satisfaction)


func check_invariants(society: PopulationManager, label: String) -> void:
	# 1. Unique identifiers.
	var unique_ok := true
	var seen_households: Dictionary = {}
	for household_id in society.households:
		if seen_households.has(household_id):
			unique_ok = false
		seen_households[household_id] = true
	check(unique_ok, "%s: household ids unique" % label)
	# 2/3. Family-tree consistency and no self-parent.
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
						# Parent's record must know the child through the child's own link; ensure child is in children_of.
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
	# 4. Birth limit per couple (including deceased children).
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
	# 7. One active household per living person; member lists consistent.
	var household_ok := true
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
	# 14. Closed households have no residents and no assets.
	var closed_ok := true
	for household_id in society.closed_household_ids:
		if society.households.has(household_id):
			closed_ok = false
		if society.treasury.balance("house_%d" % household_id) != 0:
			closed_ok = false
	check(closed_ok, "%s: closed households have no residents or assets" % label)
	# 13/15. Ledger and account integrity.
	var ledger_ok := true
	for entry in society.treasury.ledger:
		if int(entry["amount"]) <= 0 or str(entry["reason"]) == "":
			ledger_ok = false
	for account_id in society.treasury.accounts:
		if account_id != "trader" and society.treasury.balance(account_id) < 0:
			ledger_ok = false
	check(ledger_ok, "%s: ledger entries positive with reasons; no negative accounts" % label)


func auto_assign_jobs(society: PopulationManager) -> void:
	var adults: Array[PersonData] = []
	for person in society.persons.values():
		if person.alive and not person.departed and person.age >= PopulationManager.ADULT_AGE:
			adults.append(person)
		elif person.alive and person.job_id != &"":
			society.assign_job(person.id, &"")
	# Public roles: one builder and one guard in the village.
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
	# Every household with adults needs a farmer first (food security).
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
	# Village needs one woodcutter and one quarryman; the rest farm.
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
				# No new house affordable: try to share an existing household with room.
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


func test_three_generations_and_invariants() -> void:
	var society := make_society(11, true)
	set_all_average(society)
	assign_table_jobs(society)
	var seasons: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
	var max_depth := 0
	var max_population := 0
	for step in 110:
		var season: String = seasons[step % 4]
		var year := 1 + step / 4
		society.process_season(season, year)
		auto_assign_jobs(society)
		auto_partner(society)
		max_population = maxi(max_population, society.population())
		for person in society.persons.values():
			max_depth = maxi(max_depth, generation_of(society, person))
	check(max_depth >= 2, "three or more generations exist (max depth %d)" % max_depth)
	check(max_population >= 12, "population grew beyond the founders (peak %d)" % max_population)
	check(society.population() >= 1, "village is still inhabited after 110 seasons (%d alive)" % society.population())
	check_invariants(society, "110-season run")
	# Every generation has at least one recorded person.
	var depth_counts: Dictionary = {}
	for person in society.persons.values():
		var depth := generation_of(society, person)
		depth_counts[depth] = int(depth_counts.get(depth, 0)) + 1
	print("INFO generations recorded: ", depth_counts, " population=", society.population(),
		" households=", society.households.size(), " treasury=", society.treasury.balance("treasury"))


func test_save_load_roundtrip() -> void:
	var society := make_society(5, true)
	set_all_average(society)
	assign_table_jobs(society)
	var seasons: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
	for step in 12:
		society.process_season(seasons[step % 4], 1 + step / 4)
		auto_assign_jobs(society)
		auto_partner(society)
	# JSON round-trip matches the real save file path.
	var json_text := JSON.stringify(society.to_dict())
	var parsed: Variant = JSON.parse_string(json_text)
	check(typeof(parsed) == TYPE_DICTIONARY, "save data serializes to JSON")
	var copy := PopulationManager.new()
	copy.setup(999, true)
	copy.from_dict(parsed)
	check(copy.persons.size() == society.persons.size(), "person count preserved (%d)" % copy.persons.size())
	check(copy.households.size() == society.households.size(), "household count preserved")
	check(copy.families.size() == society.families.size(), "families preserved")
	check(copy.treasury.accounts == society.treasury.accounts, "all account balances preserved")
	check(copy.closed_household_ids == society.closed_household_ids, "closed households preserved")
	var persons_ok := true
	for person in society.persons.values():
		if not copy.persons.has(person.id):
			persons_ok = false
			continue
		var other: PersonData = copy.persons[person.id]
		if other.age != person.age or other.alive != person.alive or other.departed != person.departed:
			persons_ok = false
		if other.job_id != person.job_id or other.household_id != person.household_id:
			persons_ok = false
		if other.family_id != person.family_id or other.father_id != person.father_id:
			persons_ok = false
		if other.mother_id != person.mother_id or other.partner_id != person.partner_id:
			persons_ok = false
		if other.pregnant != person.pregnant or other.sex != person.sex:
			persons_ok = false
		if other.attributes != person.attributes:
			persons_ok = false
	check(persons_ok, "every person field preserved through JSON save/load")
	var households_ok := true
	for household in society.households.values():
		if not copy.households.has(household.id):
			households_ok = false
			continue
		var other: HouseholdData = copy.households[household.id]
		if other.member_ids != household.member_ids or other.house_level != household.house_level:
			households_ok = false
		if absf(other.satisfaction - household.satisfaction) > 0.001:
			households_ok = false
		if absf(float(other.stock["food"]) - float(household.stock["food"])) > 0.001:
			households_ok = false
		if other.orphaned != household.orphaned or other.guardian_kind != household.guardian_kind:
			households_ok = false
	check(households_ok, "households, stocks, satisfaction and guardians preserved")
	# Continue one more season on both: results must match.
	var next_season: String = seasons[12 % 4]
	var year_next := 1 + 12 / 4
	var original_summary := society.process_season(next_season, year_next)
	var copy_summary := copy.process_season(next_season, year_next)
	check(int(original_summary["treasury"]) == int(copy_summary["treasury"]), "next season treasury matches after load")
	check(original_summary["household_coins"] == copy_summary["household_coins"], "next season household balances match after load")
	check(society.population() == copy.population(), "next season population matches after load")
	check_invariants(copy, "after save/load")


func _init() -> void:
	test_aging_and_skill_growth()
	test_conception_conditions()
	test_birth_and_inheritance_formula()
	test_partnership_rules()
	test_inheritance_and_orphans()
	test_loans()
	test_three_generations_and_invariants()
	test_save_load_roundtrip()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
