extends SceneTree
## S6 checks: public services (school, church, healer) paid from the treasury, their
## satisfaction and death effects, school and home literacy, knowledge growth, apprentice
## job-skill bonus, church religiousness drift, optional population goals 20 and 50.
## Run: godot --headless --path . --script res://tests/test_services.gd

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


func set_person(person: PersonData, age: int = 25, intellect: int = 50, literacy: int = 0,
		religiousness: int = 50, knowledge: int = 50) -> void:
	person.age = age
	person.attributes = {
		"strength": 50, "speed": 50, "technical": 50, "intellect": intellect, "resilience": 50,
		"literacy": literacy, "knowledge": knowledge, "religiousness": religiousness,
	}
	person.skills = {}
	person.pregnant = false


func add_person(society: PopulationManager, household_id: int, age: int, intellect: int = 50,
		literacy: int = 0, religiousness: int = 50, knowledge: int = 0,
		father_id: int = -1, mother_id: int = -1) -> PersonData:
	var person := PersonData.new()
	person.id = society.next_person_id
	society.next_person_id += 1
	person.name = "Extra%d" % person.id
	person.sex = PersonData.Sex.MALE
	person.father_id = father_id
	person.mother_id = mother_id
	person.household_id = household_id
	set_person(person, age, intellect, literacy, religiousness, knowledge)
	society.persons[person.id] = person
	if society.households.has(household_id):
		var household: HouseholdData = society.households[household_id]
		household.member_ids.append(person.id)
		person.family_id = household.id
	return person


func assign_no_guard_jobs(society: PopulationManager) -> void:
	var plan: Array[StringName] = [
		&"woodcutter", &"farmer", &"quarryman", &"farmer",
		&"builder", &"farmer", &"builder", &"farmer",
	]
	for index in plan.size():
		society.assign_job(index + 1, plan[index])


func approx(value: float, expected: float, tolerance: float = 0.01) -> bool:
	return absf(value - expected) <= tolerance


# ------------------------------------------------------------------ 1. service purchase

func test_service_purchase() -> void:
	var society := make_society(3, true)
	check(PopulationManager.SERVICE_ORDER == [&"school", &"church", &"healer"],
		"service order is school, church, healer")
	check(society.service_cost(&"school") == 15000 and society.service_cost(&"church") == 12000
		and society.service_cost(&"healer") == 10000, "service costs are 150 / 120 / 100 coins")
	check(not society.service_open(&"school") and not society.service_open(&"church")
		and not society.service_open(&"healer"), "no service is open in a new village")
	var before := society.treasury.total_village_coins()
	var result := society.open_service(&"school")
	check(bool(result["ok"]) and int(result["cost"]) == 15000, "opening the school succeeds for 150 coins")
	check(society.has_school and society.service_open(&"school"), "school flag is set")
	check(society.treasury.balance("treasury") == PopulationManager.START_TREASURY - 15000,
		"treasury pays the school cost (850.00 left)")
	check(society.treasury.balance("trader") == 15000 and society.treasury.total_village_coins() == before - 15000,
		"the payment leaves the village and lands in the external trader account")
	var last: Dictionary = society.treasury.ledger[-1]
	check(last["from"] == "treasury" and last["to"] == "trader" and last["reason"] == "service_school",
		"ledger records the service payment with its reason")
	var again := society.open_service(&"school")
	check(not bool(again["ok"]) and str(again["reason"]) == "already open", "an open service cannot be bought twice")
	var unknown := society.open_service(&"castle")
	check(not bool(unknown["ok"]) and str(unknown["reason"]) == "unknown service", "unknown services are refused")
	# Drain the treasury below the church cost, then try to open it.
	society.treasury.transfer("treasury", "trader", society.treasury.balance("treasury") - 500, "test_drain")
	var poor := society.open_service(&"church")
	check(not bool(poor["ok"]) and str(poor["reason"]) == "insufficient treasury" and not society.has_church,
		"insufficient treasury refuses the church and leaves the flag closed")
	check(society.treasury.balance("treasury") == 500, "a refused purchase changes no balance")
	# Save/load keeps the service flags.
	var copy := make_society(9, true)
	copy.from_dict(JSON.parse_string(JSON.stringify(society.to_dict())))
	check(copy.has_school and not copy.has_church and not copy.has_healer, "service flags survive save/load")
	society.free()
	copy.free()


# ------------------------------------------------------------------ 2. satisfaction and service modifiers

func test_satisfaction_modifiers() -> void:
	var society := make_society(3, true)
	for person in society.persons.values():
		set_person(person)
	assign_no_guard_jobs(society)
	var devout: PersonData = society.persons[1]
	devout.attributes["religiousness"] = 80
	var devout_home: HouseholdData = society.households[1]
	var plain_home: HouseholdData = society.households[2]
	# Ample food and wood keep availability out of the modifier checks (no shortage, no spoilage).
	for household in society.households.values():
		household.stock = {"food": 100.0, "wood": 20.0, "stone": 0.0}
	society.process_season("SPRING", 1)
	check(approx(devout_home.satisfaction, 67.5),
		"devout household without a church loses 10 target satisfaction (%.2f)" % devout_home.satisfaction)
	check(approx(plain_home.satisfaction, 70.0), "non-devout household stays content (%.2f)" % plain_home.satisfaction)
	# School and healer: +5 each; the devout penalty stays until the church opens.
	check(bool(society.open_service(&"school")["ok"]) and bool(society.open_service(&"healer")["ok"]),
		"school and healer open")
	for household in society.households.values():
		household.stock = {"food": 100.0, "wood": 20.0, "stone": 0.0}
	society.process_season("SUMMER", 1)
	check(approx(devout_home.satisfaction, 68.125),
		"school + healer raise the devout target to 70 (%.3f)" % devout_home.satisfaction)
	check(approx(plain_home.satisfaction, 72.5),
		"school + healer raise the plain target to 80 (%.3f)" % plain_home.satisfaction)
	check(bool(society.open_service(&"church")["ok"]), "church opens")
	for household in society.households.values():
		household.stock = {"food": 100.0, "wood": 20.0, "stone": 0.0}
	society.process_season("AUTUMN", 1)
	check(approx(devout_home.satisfaction, 71.09375),
		"church removes the devout penalty, target 80 (%.4f)" % devout_home.satisfaction)
	check(approx(plain_home.satisfaction, 74.375),
		"plain household keeps moving toward the 80 target (%.4f)" % plain_home.satisfaction)
	# Healer lowers the death chance from age 55.
	var elder: PersonData = society.persons[3]
	elder.age = 65
	var with_healer := society.death_chance(elder, "SPRING")
	society.has_healer = false
	var without_healer := society.death_chance(elder, "SPRING")
	check(approx(with_healer, 0.09) and approx(without_healer, 0.11),
		"healer lowers the age-65 death chance from 11%% to 9%% (%.3f vs %.3f)" % [without_healer, with_healer])
	society.free()


# ------------------------------------------------------------------ 3. school, home literacy, knowledge, apprentice skill, church drift

func test_learning_and_drift() -> void:
	var society := make_society(4, false)
	for person in society.persons.values():
		set_person(person)
	var father: PersonData = society.persons[1]
	var mother: PersonData = society.persons[2]
	var home: HouseholdData = society.households[1]
	home.stock = {"food": 100.0, "wood": 50.0, "stone": 0.0}
	set_person(father, 25, 50, 60, 50, 50)      # literate guardian (literacy 60)
	set_person(mother, 25, 50, 0, 50, 50)
	society.assign_job(father.id, &"farmer")
	society.assign_job(mother.id, &"farmer")
	var child: PersonData = add_person(society, 1, 8, 40, 0, 50, 0, father.id, mother.id)
	var toddler: PersonData = add_person(society, 1, 3, 50, 0, 50, 0, father.id, mother.id)
	var apprentice: PersonData = add_person(society, 1, 15, 60, 0, 50, 0, father.id, mother.id)
	var pupil: PersonData = add_person(society, 1, 16, 50, 0, 50, 0, father.id, mother.id)
	check(society.assign_job(apprentice.id, &"farmer"), "youth can be apprenticed at 14-17")
	# Season 1: no school yet. Home literacy only; apprentice learns the trade twice as fast.
	society.process_season("SPRING", 1)
	check(int(child.attributes["literacy"]) == 2 and int(child.attributes["knowledge"]) == 0,
		"age 8 child without school learns only 2 literacy at home (%d)" % int(child.attributes["literacy"]))
	check(int(toddler.attributes["literacy"]) == 2, "age 3 toddler gets home literacy (+2)")
	check(approx(float(apprentice.skills.get(&"farmer", 0.0)), 8.8),
		"apprentice to a parent's trade learns twice as fast (%.1f)" % float(apprentice.skills.get(&"farmer", 0.0)))
	check(int(apprentice.attributes["knowledge"]) == 1,
		"working youth gains 1 knowledge at work (%d)" % int(apprentice.attributes["knowledge"]))
	check(int(pupil.attributes["literacy"]) == 2 and int(pupil.attributes["knowledge"]) == 0,
		"idle youth without school gets home literacy only")
	check(int(father.attributes["knowledge"]) == 51, "adult worker gains 1 knowledge at work")
	check(approx(float(father.skills.get(&"farmer", 0.0)), 4.0), "adult job skill grows by 2 + intellect/25 (%.1f)" % float(father.skills.get(&"farmer", 0.0)))
	check(int(father.attributes["literacy"]) == 60 and int(father.attributes["religiousness"]) == 50,
		"adults do not learn literacy at school and religiousness does not drift without a church")
	# Season 2: school open. Pupils learn at school; the apprentice keeps working instead.
	check(bool(society.open_service(&"school")["ok"]), "school opens")
	society.process_season("SUMMER", 1)
	# child: 2 + home 2 + round(5 + 40/20) 7 = 11; knowledge 0 + 3 = 3
	check(int(child.attributes["literacy"]) == 11 and int(child.attributes["knowledge"]) == 3,
		"school child gains 5 + intellect/20 literacy and 3 knowledge (%d, %d)" % [int(child.attributes["literacy"]), int(child.attributes["knowledge"])])
	check(int(toddler.attributes["literacy"]) == 4, "toddler below school age keeps home literacy only")
	# apprentice: literacy 2 + 2 = 4, knowledge 1 + 1 = 2, skill 8.8 * 2 = 17.6, no school gain
	check(int(apprentice.attributes["literacy"]) == 4 and int(apprentice.attributes["knowledge"]) == 2,
		"apprenticed youth gains no school lessons (%d literacy, %d knowledge)" % [int(apprentice.attributes["literacy"]), int(apprentice.attributes["knowledge"])])
	check(approx(float(apprentice.skills.get(&"farmer", 0.0)), 17.6), "apprentice skill keeps doubling (%.1f)" % float(apprentice.skills.get(&"farmer", 0.0)))
	# pupil: home 2 + round(5 + 50/20 = 7.5) 8 + 2 previous = 12; knowledge 3
	check(int(pupil.attributes["literacy"]) == 12 and int(pupil.attributes["knowledge"]) == 3,
		"idle youth at school gains 5 + intellect/20 and 3 knowledge (%d, %d)" % [int(pupil.attributes["literacy"]), int(pupil.attributes["knowledge"])])
	# Season 3: church opens; religiousness drifts +1 from age 6, not for the under-6 child.
	check(bool(society.open_service(&"church")["ok"]), "church opens")
	society.process_season("AUTUMN", 1)
	check(int(father.attributes["religiousness"]) == 51 and int(child.attributes["religiousness"]) == 51,
		"church attendance drifts religiousness up by 1 from age 6")
	check(int(toddler.attributes["religiousness"]) == 50,
		"child below age 6 does not drift with church (age %d at season start)" % (toddler.age - 1))
	check(int(father.attributes["literacy"]) == 60, "adult literacy is unchanged by the school")
	society.free()


# ------------------------------------------------------------------ 4. optional goals 20 and 50

func test_population_goals() -> void:
	var society := make_society(6, false)
	check(society.population() == 8 and society.population_goal() == 20, "goal starts at 20 people")
	for i in 12:
		add_person(society, 1, 25)
	check(society.population() == 20 and society.population_goal() == 50, "after 20 people the next goal is 50")
	for i in 30:
		add_person(society, 1, 25)
	check(society.population() == 50 and society.population_goal() == 50, "50 is the final optional milestone")
	society.free()


func _init() -> void:
	test_service_purchase()
	test_satisfaction_modifiers()
	test_learning_and_drift()
	test_population_goals()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
