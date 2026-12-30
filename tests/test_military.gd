extends SceneTree
## Headless rule checks for M04: Soldier System + Military Equipment Production.
## Covers equipment core, templates/loadouts, attributes, production, citizen equipment,
## durability/repair, recovery/salvage, soldier lifecycle, skills/roles/training,
## season integration and save/load invariants.
## Run: godot --headless --path . --script res://tests/test_military.gd

var checks: int = 0
var failures: int = 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label)


func make_world(seed_value: int, with_store: bool = true) -> Dictionary:
	var society := PopulationManager.new()
	society.setup(seed_value, true)
	var military := MilitaryManager.new()
	military.setup(society, seed_value, with_store)
	return {"society": society, "military": military, "equipment": military.equipment}


func set_average(person: PersonData, strength: float = 50.0, resilience: float = 50.0,
		intellect: float = 50.0) -> void:
	person.age = 25
	person.attributes = {
		"strength": int(strength), "speed": 50, "technical": 50, "intellect": int(intellect),
		"resilience": int(resilience), "literacy": 0, "knowledge": 50, "religiousness": 50,
	}
	person.skills = {}
	person.pregnant = false


func has_history(profile: SoldierServiceProfile, event_type: String) -> bool:
	for entry in profile.history:
		if str(entry.get("event_type", "")) == event_type:
			return true
	return false


func profile_matches(a: SoldierServiceProfile, b: SoldierServiceProfile) -> bool:
	if a.person_id != b.person_id or a.service_type != b.service_type or a.service_status != b.service_status:
		return false
	if a.rank_index != b.rank_index or a.assigned_role_id != b.assigned_role_id:
		return false
	if a.seasons_served != b.seasons_served or a.unpaid_wages != b.unpaid_wages:
		return false
	if a.civilian_job_id != b.civilian_job_id or a.readiness_state != b.readiness_state:
		return false
	if a.history.size() != b.history.size() or a.last_processed_season != b.last_processed_season:
		return false
	if a.last_paid_season != b.last_paid_season or a.skills.size() != b.skills.size():
		return false
	for skill_id in a.skills:
		if SoldierRules.skill_level(a, skill_id) != SoldierRules.skill_level(b, skill_id):
			return false
		if absf(SoldierRules.skill_xp(a, skill_id) - SoldierRules.skill_xp(b, skill_id)) > 0.001:
			return false
	for key in a.military:
		if absf(float(a.military[key]) - float(b.military.get(key, 0.0))) > 0.001:
			return false
	return absf(a.morale() - b.morale()) < 0.001 and absf(a.fatigue() - b.fatigue()) < 0.001


# ------------------------------------------------------------------ 1. equipment core

func test_equipment_core() -> void:
	var world := make_world(1, false)
	var eq: EquipmentManager = world["military"].equipment
	check(eq.definitions.size() == 10, "10 equipment definitions loaded from resources")
	check(eq.recipes.size() == 10, "10 production recipes loaded")
	check(eq.templates.size() == 4, "4 equipment templates loaded")
	check(eq.salvage_recipes.size() == 10, "10 salvage recipes loaded")
	var defs_ok := true
	for def_id in eq.definitions:
		var definition: EquipmentDefinition = eq.definitions[def_id]
		if definition.definition_id != def_id or definition.display_name == "" \
				or definition.compatible_slots.is_empty() or definition.base_durability <= 0.0 \
				or definition.base_market_value <= 0:
			defs_ok = false
	check(defs_ok, "every definition is data-driven with slots, durability and value")
	check(eq.definitions[&"weapon_spear"].tags.has(&"polearm")
		and eq.definitions[&"weapon_bow"].tags.has(&"ranged"), "definitions carry capability tags, not soldier classes")
	check(eq.definitions[&"weapon_sword"].category == &"weapon"
		and eq.definitions[&"armor_mail"].category == &"body_armor", "definitions are generic item categories")
	var a := eq.add_instance(&"weapon_spear", "government", 0, 0.8)
	var b := eq.add_instance(&"weapon_spear", "government", 0, 0.8)
	check(a > 0 and b > 0 and a != b, "two items from the same definition get unique instance ids")
	var inst_a: EquipmentInstance = eq.get_instance(a)
	check(inst_a.owner_type == "government" and inst_a.owner_id == 0, "instance owner recorded")
	check(inst_a.inventory_id == EquipmentManager.GOVERNMENT_ARMORY and inst_a.custodian_person_id == -1
		and inst_a.item_status == EquipmentInstance.IN_STORAGE, "new instance stored in the government armory")
	var expected_max := roundf(80.0 * (0.8 + 0.2 * 0.8) * 10.0) / 10.0
	check(absf(inst_a.maximum_durability - expected_max) < 0.01,
		"max durability scales with quality (%.1f)" % inst_a.maximum_durability)
	check(absf(inst_a.condition_ratio() - 1.0) < 0.001, "new item starts at full condition")
	check(eq.add_instance(&"weapon_spear", "household", 0) == -1, "household owner without id is rejected")
	check(eq.add_instance(&"unknown_item", "government", 0) == -1, "unknown definition is rejected")
	# Ownership vs custody
	check(eq.assign_item(1, a), "government item assigned to person 1")
	check(inst_a.item_status == EquipmentInstance.ASSIGNED and inst_a.custodian_person_id == 1
		and inst_a.owner_type == "government" and inst_a.inventory_id == "loadout_1",
		"custody changes while ownership stays government")
	check(eq.assign_item(2, a) == false, "an assigned item cannot be assigned to a second person")
	var c := eq.add_instance(&"weapon_club", "government", 0, 0.8)
	check(eq.assign_item(1, c) == false, "occupied slot is not overwritten silently")
	check(eq.assign_item(1, c, &"OFF_HAND") == false, "incompatible slot is rejected")
	check(eq.get_instance(c).item_status == EquipmentInstance.IN_STORAGE, "refused assignment leaves the item in storage")
	check(eq.unassign_item(1, &"MAIN_HAND"), "unassign returns the item")
	check(inst_a.item_status == EquipmentInstance.IN_STORAGE and inst_a.custodian_person_id == -1
		and inst_a.inventory_id == EquipmentManager.GOVERNMENT_ARMORY, "unassigned item returns to the armory")
	check(eq.assign_item(1, c), "freed slot accepts another item")
	check(eq.assign_item(1, c) == false, "same instance cannot be assigned twice")
	# Private ownership rules
	var private_item := eq.add_instance(&"weapon_club", "household", 1, 0.9)
	check(eq.assign_item(2, private_item) == false, "private item cannot be assigned without militia authorization")
	check(eq.assign_item(2, private_item, &"", true) == false, "private item needs owner service-use authorization")
	check(eq.authorize_service_use(private_item, true), "owner authorizes service use")
	check(eq.assign_item(2, private_item, &"", false) == false, "private item still refused without militia context")
	check(eq.assign_item(2, private_item, &"", true), "authorized private item assigned in militia context")
	var private_inst: EquipmentInstance = eq.get_instance(private_item)
	check(private_inst.owner_type == "household" and private_inst.owner_id == 1
		and private_inst.custodian_person_id == 2, "private ownership and custody stay distinct")
	check(eq.authorize_service_use(a, true) == false, "government item needs no service-use authorization")
	check(eq.invariant_violations().is_empty(), "equipment invariants hold after ownership/custody operations")


# ------------------------------------------------------------------ 2. templates and loadouts

func test_templates_and_loadouts() -> void:
	var world := make_world(2, false)
	var eq: EquipmentManager = world["military"].equipment
	var spear := eq.add_instance(&"weapon_spear", "government", 0, 0.9)
	var gambeson := eq.add_instance(&"armor_gambeson", "government", 0, 0.9)
	var boots := eq.add_instance(&"boots_leather", "government", 0, 0.9)
	eq.add_instance(&"weapon_sword", "government", 0, 0.95)
	var preview := eq.apply_template(1, &"template_standard_issue", false)
	check(bool(preview["ok"]) and not bool(preview["applied"]), "template preview is not applied")
	check(eq.get_loadout(1) == null, "preview creates no loadout")
	check(eq.get_instance(spear).item_status == EquipmentInstance.IN_STORAGE, "preview leaves items untouched")
	check(preview["changes"].size() == 3, "preview lists three slot assignments")
	var applied := eq.apply_template(1, &"template_standard_issue", true)
	check(bool(applied["applied"]) and applied["missing"].is_empty(), "confirmed template fills all slots")
	var loadout: EquipmentLoadout = eq.get_loadout(1)
	check(loadout != null and loadout.assigned_instances.size() == 3, "loadout has three assigned instances")
	check(int(loadout.assigned_instances.get(&"MAIN_HAND", -1)) == spear, "MAIN_HAND holds the spear instance")
	check(int(loadout.assigned_instances.get(&"BODY", -1)) == gambeson
		and int(loadout.assigned_instances.get(&"FEET", -1)) == boots, "BODY and FEET hold their instances")
	check(loadout.source_template_id == &"template_standard_issue" and loadout.validation_state == &"VALID",
		"loadout records source template and valid state")
	check(eq.active_instance_count() == 4, "template application does not create or duplicate equipment")
	var again := eq.apply_template(1, &"template_standard_issue", true)
	check(again["changes"].is_empty() and again["missing"].is_empty(), "re-applying the same template changes nothing")
	check(eq.get_loadout(1).assigned_instances.size() == 3, "no duplicate assignments after re-apply")
	var applied2 := eq.apply_template(2, &"template_standard_issue", true)
	check(bool(applied2["applied"]) and applied2["missing"].size() == 3, "second soldier reports three missing slots (no stock)")
	var loadout2: EquipmentLoadout = eq.get_loadout(2)
	check(loadout2 != null and loadout2.assigned_instances.is_empty()
		and loadout2.validation_state == &"INCOMPLETE", "second loadout is incomplete and independent")
	check(loadout.assigned_instances.size() == 3, "first loadout is untouched by the second soldier")
	# Template edit and explicit replacement
	eq.create_template(&"template_custom", "Custom", {&"MAIN_HAND": &"weapon_sword", &"BODY": &"armor_gambeson"})
	var preview_replace := eq.apply_template(1, &"template_custom", false)
	check(bool(preview_replace["requires_confirmation"]), "replacing an existing slot requires confirmation")
	check(int(loadout.assigned_instances.get(&"MAIN_HAND", -1)) == spear, "preview of replacement leaves the spear in place")
	var replaced := eq.apply_template(1, &"template_custom", true)
	check(bool(replaced["applied"]) and replaced["missing"].is_empty(), "confirmed replacement applied")
	check(int(loadout.assigned_instances.get(&"MAIN_HAND", -1)) != spear, "spear replaced in MAIN_HAND")
	check(eq.get_instance(spear).item_status == EquipmentInstance.IN_STORAGE
		and eq.get_instance(spear).inventory_id == EquipmentManager.GOVERNMENT_ARMORY, "replaced spear returned to the armory")
	check(int(loadout.assigned_instances.get(&"BODY", -1)) == gambeson, "matching slot kept its instance")
	check(int(loadout.assigned_instances.get(&"FEET", -1)) == boots, "slot not in the template keeps its individual override")
	check(loadout.source_template_id == &"template_custom" and loadout.validation_state == &"VALID",
		"loadout records the new template and revision")
	var revision_before: int = int(eq.templates[&"template_custom"].revision)
	check(eq.update_template_slot(&"template_custom", &"BODY", &"armor_mail"), "template edited to require mail")
	check(eq.templates[&"template_custom"].revision == revision_before + 1, "template revision increments on edit")
	check(int(loadout.assigned_instances.get(&"BODY", -1)) == gambeson, "template edit does not silently overwrite the individual loadout")
	var preview_edit := eq.apply_template(1, &"template_custom", false)
	check(bool(preview_edit["requires_confirmation"]) and preview_edit["changes"].size() == 1,
		"re-applying the edited template previews one replacement")
	check(eq.apply_template(1, &"template_missing")["ok"] == false, "unknown template is reported")
	var returned := eq.unassign_all(1)
	check(returned == 3 and loadout.assigned_instances.is_empty(), "unassign_all returns every item")
	check(eq.get_instance(gambeson).item_status == EquipmentInstance.IN_STORAGE
		and eq.get_instance(boots).item_status == EquipmentInstance.IN_STORAGE, "returned items are back in storage")
	check(eq.invariant_violations().is_empty(), "equipment invariants hold after template operations")


# ------------------------------------------------------------------ 3. attributes and condition

func test_performance_and_attributes() -> void:
	var world := make_world(3, false)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var eq: EquipmentManager = military.equipment
	var person: PersonData = society.persons[1]
	set_average(person, 60.0, 60.0, 60.0)
	check(bool(military.recruit_professional(1)["ok"]), "person 1 recruited for attribute test")
	var profile := military.active_profile(1)
	check(profile.readiness_state == SoldierRules.READINESS_READY_WITH_LIMITATIONS,
		"unequipped soldier is READY_WITH_LIMITATIONS")
	var base_perf := military.performance(1)
	check(base_perf.has("service_effectiveness")
		and int(base_perf["formula_version"]) == SoldierPerformanceCalculator.FORMULA_VERSION,
		"performance returns versioned derived values")
	check(absf(float(base_perf["attack"])) < 0.001 and absf(float(base_perf["protection"])) < 0.001,
		"unarmoured soldier has no equipment contribution")
	var sword := eq.add_instance(&"weapon_sword", "government", 0, 1.0)
	check(military.assign_equipment(1, sword), "sword issued to soldier")
	check(profile.readiness_state == SoldierRules.READINESS_READY, "equipped soldier becomes READY")
	var with_sword := military.performance(1)
	check(float(with_sword["attack"]) > float(base_perf["attack"]) + 10.0,
		"weapon raises attack (%.1f)" % float(with_sword["attack"]))
	check(float(with_sword["equipment_proficiency"]) > float(base_perf["equipment_proficiency"]),
		"handling bonus raises equipment proficiency")
	check(absf(float(with_sword["endurance"]) - float(base_perf["endurance"])) < 0.001,
		"weapon does not change endurance (only relevant values)")
	check(absf(float(with_sword["group_reliability"]) - float(base_perf["group_reliability"])) < 0.001,
		"weapon does not change group reliability")
	var mail := eq.add_instance(&"armor_mail", "government", 0, 1.0)
	check(military.assign_equipment(1, mail), "mail shirt issued")
	var with_mail := military.performance(1)
	check(float(with_mail["protection"]) > 25.0
		and float(with_mail["defensive_readiness"]) > float(with_sword["defensive_readiness"]),
		"armour raises protection and defensive readiness")
	check(float(with_mail["movement"]) < float(with_sword["movement"]), "heavy armour lowers movement")
	var before_damage := military.performance(1)
	eq.damage_item(mail, 90.0)
	var damaged := military.performance(1)
	check(eq.get_instance(mail).condition_band() == EquipmentRules.DAMAGED, "mail at 25% is Damaged")
	check(float(damaged["protection"]) < float(before_damage["protection"]), "damaged armour contributes less protection")
	check(float(damaged["defensive_readiness"]) < float(before_damage["defensive_readiness"]),
		"damaged armour lowers defensive readiness")
	check(absf(float(damaged["endurance"]) - float(before_damage["endurance"])) < 0.001,
		"armour condition does not change endurance")
	check(absf(float(damaged["service_effectiveness"]) - float(before_damage["service_effectiveness"])) < 0.001,
		"armour condition does not change service effectiveness")
	check(absf(float(damaged["group_reliability"]) - float(before_damage["group_reliability"])) < 0.001,
		"armour condition does not change group reliability")
	check(float(damaged["attack"]) == float(before_damage["attack"]),
		"damaging armour leaves the weapon attack unchanged")
	eq.damage_item(mail, 30.0)
	var broken := military.performance(1)
	check(eq.get_instance(mail).condition_band() == EquipmentRules.BROKEN, "zero durability is the BROKEN band")
	check(float(broken["protection"]) < 0.001, "broken armour contributes nothing")
	check(int(person.attributes["strength"]) == 60 and int(person.attributes["resilience"]) == 60,
		"performance calculation does not overwrite person attributes")
	check(not person.attributes.has("power") and not person.attributes.has("defensive_readiness"),
		"derived values are not stored on the person")
	# Skill remains meaningful with the same high-quality equipment
	var unskilled := military.performance(1)
	military.add_skill_xp(profile, &"equipment_handling", 200.0)
	var skilled := military.performance(1)
	check(float(skilled["equipment_proficiency"]) > float(unskilled["equipment_proficiency"]),
		"personal skill raises equipment proficiency with the same gear")
	# Fatigue and morale modify temporary effectiveness
	profile.condition["fatigue"] = 60.0
	var tired := military.performance(1)
	check(float(tired["service_effectiveness"]) < float(skilled["service_effectiveness"]),
		"fatigue lowers temporary service effectiveness")
	profile.condition["fatigue"] = 0.0
	profile.condition["morale"] = 20.0
	var low_morale := military.performance(1)
	check(float(low_morale["service_effectiveness"]) < float(skilled["service_effectiveness"])
		and float(low_morale["group_reliability"]) < float(skilled["group_reliability"]),
		"low morale lowers effectiveness and group reliability")
	profile.condition["morale"] = 60.0
	# Condition band thresholds
	check(EquipmentRules.condition_band(0.95) == EquipmentRules.EXCELLENT, "95% is Excellent")
	check(EquipmentRules.condition_band(0.80) == EquipmentRules.GOOD, "80% is Good")
	check(EquipmentRules.condition_band(0.50) == EquipmentRules.WORN, "50% is Worn")
	check(EquipmentRules.condition_band(0.25) == EquipmentRules.DAMAGED, "25% is Damaged")
	check(EquipmentRules.condition_band(0.05) == EquipmentRules.CRITICAL, "5% is Critical")
	check(EquipmentRules.condition_band(0.0) == EquipmentRules.BROKEN, "0% is Broken")
	check(eq.invariant_violations().is_empty(), "equipment invariants hold after attribute checks")


# ------------------------------------------------------------------ 4. production

func test_production_jobs() -> void:
	var world := make_world(4, false)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var eq: EquipmentManager = military.equipment
	var treasury_before := society.treasury.balance("treasury")
	var trader_before := society.treasury.balance("trader")
	check(eq.buy_material("wood", 10), "government buys 10 wood from the trader")
	check(society.treasury.balance("treasury") == treasury_before - 2000, "treasury pays 20 coins for 10 wood")
	check(society.treasury.balance("trader") == trader_before + 2000, "trader receives the material payment")
	check(absf(float(eq.store["wood"]) - 10.0) < 0.001, "wood stock increases by exactly 10")
	var ledger_entry: Dictionary = society.treasury.ledger[society.treasury.ledger.size() - 1]
	check(str(ledger_entry["reason"]) == "material_purchase", "material purchase recorded in the ledger")
	check(eq.buy_material("wood", 0) == false and eq.buy_material("gold", 5) == false, "invalid material purchase rejected")
	var wood_before := float(eq.store["wood"])
	check(eq.queue_job(&"recipe_weapon_sword", &"metalworking") == -1, "sword job refused without iron")
	check(absf(float(eq.store["wood"]) - wood_before) < 0.001 and eq.jobs.is_empty(),
		"refused job consumes nothing and creates no job")
	check(eq.queue_job(&"recipe_weapon_spear", &"metalworking") == -1, "recipe refused in the wrong workshop type")
	eq.store["iron"] = 2.0
	var iron_before := float(eq.store["iron"])
	var job_id := eq.queue_job(&"recipe_weapon_spear", &"woodworking")
	check(job_id > 0, "spear job queued")
	var job: ProductionJob = eq.jobs[job_id]
	check(job.status == ProductionJob.IN_PROGRESS, "job starts when materials are available")
	check(absf(float(eq.store["wood"]) - (wood_before - 2.0)) < 0.001
		and absf(float(eq.store["iron"]) - (iron_before - 1.0)) < 0.001,
		"job start consumes exact recipe inputs")
	var progress0 := job.progress
	eq.advance(0.0)
	check(job.progress == progress0, "zero simulation delta (paused) advances nothing")
	eq.advance(10.0)
	check(absf(job.progress - 10.0) < 0.001 and job.status == ProductionJob.IN_PROGRESS,
		"10 s advance moves progress to 10")
	var count_before := eq.instances.size()
	eq.advance(20.0)
	check(job.status == ProductionJob.COMPLETED, "job completes at base duration (30 s)")
	check(eq.instances.size() == count_before + 1, "completion creates exactly one equipment instance")
	var output: EquipmentInstance = eq.get_instance(job.output_instance_id)
	check(output != null and output.definition_id == &"weapon_spear" and output.owner_type == "government",
		"output is a government spear")
	check(output.production_batch_id == job.output_batch_id and output.production_batch_id != "",
		"output records its production batch")
	check(absf(output.quality - 0.67) < 0.001, "quality = base 0.6 + workshop bonus 0.07 (%.3f)" % output.quality)
	eq.advance(100.0)
	check(eq.instances.size() == count_before + 1 and job.output_instance_id == output.instance_id,
		"completed job never creates a second output")
	# Workers speed jobs up and raise quality
	eq.store["iron"] = 3.0
	eq.store["wood"] = 10.0
	var worker_id := 1
	society.persons[worker_id].skills[&"woodcutter"] = 80.0
	var job2_id := eq.queue_job(&"recipe_weapon_spear", &"woodworking")
	var job2: ProductionJob = eq.jobs[job2_id]
	check(eq.assign_worker(job2_id, worker_id), "worker assigned to running job")
	check(eq.assign_worker(job2_id, worker_id) == false, "same worker cannot be added twice")
	check(absf(eq.job_speed(job2) - 1.15) < 0.001, "assigned worker raises job speed by 15%")
	eq.advance(20.0)
	check(job2.status == ProductionJob.IN_PROGRESS and job2.progress >= 22.9,
		"worker speeds up progress (%.1f)" % job2.progress)
	var job3_id := eq.queue_job(&"recipe_weapon_spear", &"woodworking")
	check(job3_id > 0 and eq.assign_worker(job3_id, worker_id) == false,
		"worker cannot be assigned to two active jobs")
	var job3: ProductionJob = eq.jobs[job3_id]
	eq.advance(5.0)
	var progress_at_1x := job3.progress
	eq.advance(10.0)    # 5 real seconds at 2x time scale = 10 simulation seconds
	check(absf((job3.progress - progress_at_1x) - 10.0) < 0.001,
		"2x time scale applies twice the simulation delta to production")
	eq.advance(10.0)
	check(job2.status == ProductionJob.COMPLETED, "worked job completes")
	var output2: EquipmentInstance = eq.get_instance(job2.output_instance_id)
	check(output2.quality > output.quality + 0.15, "skilled worker raises production quality (%.3f)" % output2.quality)
	# Waiting for materials starts automatically
	eq.store["wood"] = 0.0
	var waiting_id := eq.queue_job(&"recipe_weapon_club", &"woodworking", true)
	check(waiting_id > 0 and eq.jobs[waiting_id].status == ProductionJob.WAITING_FOR_MATERIALS,
		"waiting job queues without consuming inputs")
	check(eq.jobs[waiting_id].input_reservations.is_empty(), "waiting job holds no reservations")
	eq.store_add("wood", 2.0)
	check(eq.jobs[waiting_id].status == ProductionJob.IN_PROGRESS, "waiting job starts as soon as materials arrive")
	var cancel_id := eq.queue_job(&"recipe_weapon_club", &"woodworking", true)
	check(cancel_id > 0 and eq.cancel_job(cancel_id), "queued job can be cancelled")
	check(eq.jobs[cancel_id].status == ProductionJob.CANCELLED and eq.cancel_job(cancel_id) == false,
		"cancelled job cannot be cancelled again")
	eq.advance(500.0)
	check(eq.jobs[cancel_id].status == ProductionJob.CANCELLED and eq.jobs[cancel_id].output_created == false,
		"cancelled job never produces output")
	check(eq.invariant_violations().is_empty(), "equipment invariants hold after production")


# ------------------------------------------------------------------ 5. citizen equipment and militia

func test_citizen_equipment_and_militia() -> void:
	var world := make_world(5, false)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var eq: EquipmentManager = military.equipment
	var person: PersonData = society.persons[1]
	set_average(person)
	society.assign_job(1, &"woodcutter")
	society.treasury.transfer("treasury", "house_1", 5000, "test_grant")
	var balance_before := society.treasury.balance("house_1")
	var trader_before := society.treasury.balance("trader")
	var stock_before := int(society.market.item_stock["weapon_spear"])
	var bought := eq.purchase_for_household(1, &"weapon_spear")
	check(bought > 0, "household buys a spear from market stock")
	var inst: EquipmentInstance = eq.get_instance(bought)
	check(inst.owner_type == "household" and inst.owner_id == 1, "citizen owns the purchased item")
	check(society.treasury.balance("house_1") == balance_before - 500, "household pays the 5 coin price")
	check(society.treasury.balance("trader") == trader_before + 500, "trader receives the equipment payment")
	check(int(society.market.item_stock["weapon_spear"]) == stock_before - 1, "market stock decreases by one")
	var entry: Dictionary = society.treasury.ledger[society.treasury.ledger.size() - 1]
	check(str(entry["reason"]) == "equipment_purchase", "purchase recorded in the ledger")
	check(absf(inst.quality - EquipmentManager.PURCHASED_QUALITY) < 0.001, "market goods have shop quality")
	check(eq.purchase_for_household(4, &"weapon_spear") == -1, "household without coins cannot buy")
	check(eq.purchase_for_household(1, &"unknown") == -1, "unknown equipment cannot be bought")
	society.market.item_stock["weapon_sword"] = 0
	check(eq.purchase_for_household(1, &"weapon_sword") == -1, "sold-out equipment cannot be bought")
	check(bool(military.mobilize_militia(1)["ok"]), "citizen mobilized as militia")
	check(person.job_id == &"woodcutter" and person.household_id == 1, "militia keeps civilian job and household")
	check(absf(military.work_factor(1) - 0.5) < 0.001, "mobilized militia works civilian job at half availability")
	check(eq.assign_item(1, bought) == false, "private item refused without service authorization")
	check(eq.authorize_service_use(bought, true), "owner authorizes service use")
	check(military.assign_equipment(1, bought), "militia equips privately owned spear")
	check(inst.owner_type == "household" and inst.owner_id == 1 and inst.custodian_person_id == 1,
		"militia custody keeps household ownership")
	check(inst.item_status == EquipmentInstance.ASSIGNED, "item marked assigned")
	var profile := military.active_profile(1)
	profile.seasons_served = 2
	var treasury_before := society.treasury.balance("treasury")
	var house_before := society.treasury.balance("house_1")
	var result := military.demobilize_militia(1)
	check(bool(result["ok"]), "militia demobilized")
	check(int(result["compensation"]) == 3000, "compensation = 2 seasons * 15 coins")
	check(society.treasury.balance("treasury") == treasury_before - 3000
		and society.treasury.balance("house_1") == house_before + 3000, "compensation paid through the ledger")
	var comp_entry: Dictionary = society.treasury.ledger[society.treasury.ledger.size() - 1]
	check(str(comp_entry["reason"]) == "militia_compensation", "compensation ledger reason recorded")
	check(inst.owner_type == "household" and inst.owner_id == 1, "private equipment keeps citizen ownership after service")
	check(inst.custodian_person_id == -1 and inst.item_status == EquipmentInstance.IN_STORAGE
		and inst.inventory_id == "household_1", "private equipment returned to the household store")
	check(absf(military.work_factor(1) - 1.0) < 0.001, "civilian availability restored after demobilization")
	check(military.active_profile(1) == null, "no active service profile after demobilization")
	check(person.job_id == &"woodcutter", "civilian job intact after demobilization")
	check(military.demobilize_militia(1)["ok"] == false, "second demobilization refused")
	check(society.treasury.balance("treasury") == treasury_before - 3000, "no duplicate compensation paid")
	check(eq.invariant_violations().is_empty(), "equipment invariants hold after militia service")


# ------------------------------------------------------------------ 6. wear and repair

func test_wear_and_repair() -> void:
	var world := make_world(6, false)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var eq: EquipmentManager = military.equipment
	society.treasury.season_label = "1 SPRING"
	var sword := eq.add_instance(&"weapon_sword", "government", 0, 1.0)
	var stored_club := eq.add_instance(&"weapon_club", "government", 0, 1.0)
	check(bool(military.recruit_professional(1)["ok"]), "soldier recruited for wear test")
	check(military.assign_equipment(1, sword), "sword assigned")
	var sword_inst: EquipmentInstance = eq.get_instance(sword)
	var wear_events := eq.apply_season_wear()
	check(wear_events == 1, "wear applies only to assigned items")
	check(absf(sword_inst.current_durability - 97.5) < 0.001, "assigned sword loses wear_per_season (2.5) durability")
	check(absf(eq.get_instance(stored_club).current_durability - 60.0) < 0.001, "stored items do not wear")
	var req_assigned := eq.request_repair(sword, &"general_repair")
	check(bool(req_assigned["ok"]) == false and str(req_assigned["reason"]) == "not_in_storage",
		"assigned item cannot enter repair")
	check(military.unassign_equipment(1, &"MAIN_HAND"), "sword returned to armory before repair")
	var req := eq.repair_requirements(sword)
	check(bool(req["repairable"]), "worn sword is repairable")
	check(int(req["cost"]) == 10 and req["materials"].has("iron")
		and int(req["materials"]["iron"]) == 1, "repair needs 1 iron and 10 hundredths for 2.5 missing points")
	eq.store["iron"] = 0.0
	var no_mat := eq.request_repair(sword, &"general_repair")
	check(bool(no_mat["ok"]) == false and str(no_mat["reason"]) == "missing_materials", "repair refused without materials")
	check(eq.repairs.is_empty() and eq.get_instance(sword).item_status == EquipmentInstance.IN_STORAGE,
		"refused repair leaves no order and no state change")
	eq.store["iron"] = 5.0
	var iron_before := float(eq.store["iron"])
	var treasury_before := society.treasury.balance("treasury")
	var ok_req := eq.request_repair(sword, &"general_repair")
	check(bool(ok_req["ok"]), "repair order accepted with materials")
	var repair_id := int(ok_req["repair_id"])
	var order: RepairOrder = eq.repairs[repair_id]
	check(order.status == RepairOrder.IN_PROGRESS, "repair starts immediately when materials are present")
	check(absf(float(eq.store["iron"]) - (iron_before - 1.0)) < 0.001, "repair consumes one iron from the store")
	check(eq.get_instance(sword).item_status == EquipmentInstance.IN_REPAIR, "item is in repair custody")
	check(society.treasury.balance("treasury") == treasury_before, "government repair consumes materials, not money")
	var duration := order.repair_duration
	eq.advance(duration * 0.5)
	check(order.status == RepairOrder.IN_PROGRESS, "repair still in progress at half duration")
	eq.advance(duration)
	check(order.status == RepairOrder.COMPLETED and order.applied, "repair completes after its duration")
	var after_inst: EquipmentInstance = eq.get_instance(sword)
	check(after_inst.item_status == EquipmentInstance.IN_STORAGE
		and after_inst.inventory_id == EquipmentManager.GOVERNMENT_ARMORY, "repaired item returns to the armory")
	check(absf(after_inst.maximum_durability - 98.5) < 0.001, "repair lowers maximum durability by 1.5")
	check(absf(after_inst.current_durability - 98.35) < 0.001, "repair restores 85% of the missing durability")
	check(after_inst.repair_history.size() == 1 and int(after_inst.repair_history[0]["repair_id"]) == repair_id,
		"repair recorded in the item history")
	var count_after := eq.instances.size()
	eq.advance(500.0)
	check(eq.instances.size() == count_after and absf(after_inst.current_durability - 98.35) < 0.001,
		"completed repair is never applied twice")
	var full_item := eq.add_instance(&"weapon_club", "government", 0, 1.0)
	var full_req := eq.request_repair(full_item, &"general_repair")
	check(bool(full_req["ok"]) == false and str(full_req["reason"]) == "full_durability",
		"item at full durability needs no repair")
	# Household-owned item pays a fee to the treasury
	society.treasury.transfer("treasury", "house_1", 5000, "test_grant")
	eq.store["wood"] = 5.0
	var bought := eq.purchase_for_household(1, &"weapon_club")
	var club: EquipmentInstance = eq.get_instance(bought)
	eq.damage_item(bought, 30.0)
	var house_before := society.treasury.balance("house_1")
	var treasury_before2 := society.treasury.balance("treasury")
	var req2 := eq.repair_requirements(bought)
	var res2 := eq.request_repair(bought, &"general_repair")
	check(bool(res2["ok"]), "household repair accepted")
	check(society.treasury.balance("house_1") == house_before - int(req2["cost"]), "household pays the repair fee")
	check(society.treasury.balance("treasury") == treasury_before2 + int(req2["cost"]),
		"repair fee goes to the treasury ledger")
	var fee_entry: Dictionary = society.treasury.ledger[society.treasury.ledger.size() - 1]
	check(str(fee_entry["reason"]) == "equipment_repair", "repair fee ledger reason recorded")
	eq.advance(500.0)
	check(club.item_status == EquipmentInstance.IN_STORAGE and club.owner_type == "household"
		and club.owner_id == 1 and club.inventory_id == "household_1",
		"repaired household item returns to the household store")
	# Waiting repair and cancellation refund
	eq.damage_item(bought, 10.0)
	eq.store["wood"] = 0.0
	var house_before2 := society.treasury.balance("house_1")
	var waiting := eq.request_repair(bought, &"general_repair", true)
	var waiting_order: RepairOrder = eq.repairs.get(int(waiting.get("repair_id", -1)))
	check(bool(waiting["ok"]) and waiting_order != null
		and waiting_order.status == RepairOrder.WAITING_FOR_MATERIALS, "repair can wait for materials")
	var waiting_fee := waiting_order.repair_cost if waiting_order != null else 0
	check(society.treasury.balance("house_1") == house_before2 - waiting_fee, "waiting repair fee is paid on request")
	check(eq.cancel_repair(waiting_order.repair_id), "waiting repair can be cancelled")
	check(society.treasury.balance("house_1") == house_before2, "cancelled repair refunds the fee")
	check(club.item_status == EquipmentInstance.IN_STORAGE and club.inventory_id == "household_1",
		"cancelled repair returns the item to storage")
	check(eq.cancel_repair(waiting_order.repair_id) == false, "cancelled repair cannot be cancelled again")
	check(eq.invariant_violations().is_empty(), "equipment invariants hold after repair")


# ------------------------------------------------------------------ 7. recovery and salvage

func test_recovery_and_salvage() -> void:
	var world := make_world(7, false)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var eq: EquipmentManager = military.equipment
	society.treasury.season_label = "1 SUMMER"
	check(bool(military.recruit_professional(1)["ok"]), "soldier recruited for recovery test")
	var sword := eq.add_instance(&"weapon_sword", "government", 0, 1.0)
	var shield := eq.add_instance(&"shield_wooden", "government", 0, 1.0)
	check(military.assign_equipment(1, sword) and military.assign_equipment(1, shield),
		"soldier equipped with sword and shield")
	eq.damage_item(sword, 60.0)
	eq.damage_item(shield, 55.0)
	var total_instances := eq.instances.size()
	check(eq.mark_battlefield_item(sword, "encounter_1"), "sword falls on the battlefield")
	check(eq.get_instance(sword).item_status == EquipmentInstance.RECOVERABLE, "sword is recoverable on the battlefield")
	check(eq.get_instance(sword).inventory_id == "battlefield_encounter_1", "sword location is the battlefield")
	var loadout: EquipmentLoadout = eq.get_loadout(1)
	check(not loadout.assigned_instances.has(&"MAIN_HAND"), "sword removed from the former loadout slot")
	check(not eq.instances_in_storage("government", 0).has(sword), "sword is not in the armory while on the battlefield")
	check(eq.mark_battlefield_item(sword, "encounter_1") == false, "same item cannot be lost twice")
	check(eq.salvage_item(shield)["ok"] == false, "assigned item cannot be salvaged")
	check(eq.invariant_violations().is_empty(), "invariants hold with an item on the battlefield")
	check(eq.recover_item(sword), "sword recovered from the battlefield")
	check(eq.instances.size() == total_instances, "recovery creates no new instance")
	check(eq.get_instance(sword).instance_id == sword
		and eq.get_instance(sword).item_status == EquipmentInstance.RECOVERED,
		"recovered item keeps its unique instance id")
	check(eq.get_instance(sword).inventory_id == EquipmentManager.RECOVERY_REGISTRY_LOCATION,
		"recovered item sits in the recovery registry")
	check(eq.recover_item(sword) == false, "an item cannot be recovered twice")
	check(eq.store_recovered(sword) == false, "uninspected item cannot be stored")
	var outcome := eq.inspect_recovered(sword)
	check(outcome == EquipmentManager.RECOVERY_NEEDS_REPAIR, "worn recovered sword needs repair (%s)" % str(outcome))
	check(eq.inspect_recovered(sword) == outcome, "re-inspection does not change the outcome")
	check(eq.store_recovered(sword), "recovered sword stored in the owner's armory")
	check(eq.get_instance(sword).item_status == EquipmentInstance.IN_STORAGE
		and eq.get_instance(sword).inventory_id == EquipmentManager.GOVERNMENT_ARMORY,
		"stored recovered sword is back in the armory")
	check(eq.store_recovered(sword) == false, "stored recovered item cannot be stored twice")
	var lost_club := eq.add_instance(&"weapon_club", "government", 0, 1.0)
	check(eq.mark_battlefield_item(lost_club, "encounter_1", false), "lost item marked unrecoverable")
	check(eq.get_instance(lost_club).item_status == EquipmentInstance.LOST
		and eq.recover_item(lost_club) == false, "unrecoverable item cannot be recovered")
	check(eq.get_instance(lost_club).inventory_id == "lost_encounter_1", "unrecoverable item stays lost")
	# Privately owned item keeps ownership through recovery
	society.treasury.transfer("treasury", "house_1", 5000, "test_grant")
	var private_club := eq.purchase_for_household(1, &"weapon_club")
	check(eq.mark_battlefield_item(private_club, "encounter_2"), "private item lost in a second encounter")
	check(eq.recover_item(private_club), "private item recovered with ownership retained")
	check(eq.get_instance(private_club).owner_type == "household"
		and eq.get_instance(private_club).owner_id == 1, "recovered private item keeps its citizen owner")
	var private_outcome := eq.inspect_recovered(private_club)
	check(private_outcome == EquipmentManager.RECOVERY_READY_FOR_STORAGE, "undamaged recovered club is ready for storage")
	check(eq.store_recovered(private_club), "recovered private club stored")
	check(eq.get_instance(private_club).inventory_id == "household_1", "private recovered item returns to the household store")
	check(eq.salvage_item(private_club)["ok"] == false, "privately owned item cannot be salvaged by the government")
	var enemy_spear := eq.add_instance(&"weapon_spear", "government", 0, 1.0)
	check(eq.mark_battlefield_item(enemy_spear, "encounter_3") and eq.recover_item(enemy_spear, "government"),
		"enemy spear recovered into the government registry")
	check(eq.get_instance(enemy_spear).owner_type == "government", "recovered enemy equipment enters government ownership")
	# Salvage
	var mail := eq.add_instance(&"armor_mail", "government", 0, 1.0)
	eq.damage_item(mail, 90.0)
	var iron_before := float(eq.store["iron"])
	var salvage := eq.salvage_item(mail)
	check(bool(salvage["ok"]) and int(salvage["outputs"].get("iron", 0)) == 1, "salvaging a damaged mail shirt yields 1 iron")
	check(absf(float(eq.store["iron"]) - (iron_before + 1.0)) < 0.001, "salvage outputs enter the government store once")
	check(eq.get_instance(mail).item_status == EquipmentInstance.SALVAGED
		and eq.get_instance(mail).inventory_id == "", "salvaged item is retired and leaves storage")
	check(eq.salvage_history.size() == 1 and int(eq.salvage_history[0]["instance_id"]) == mail,
		"salvage history links outputs to the original instance")
	var iron_after := float(eq.store["iron"])
	var second := eq.salvage_item(mail)
	check(bool(second["ok"]) == false and str(second["reason"]) == "already_salvaged", "salvaged item cannot be salvaged again")
	check(absf(float(eq.store["iron"]) - iron_after) < 0.001, "second salvage attempt yields nothing")
	# Salvage-only recovered item moves to government ownership when salvaged
	var broken_def := EquipmentDefinition.new()
	broken_def.definition_id = &"test_broken_shield"
	broken_def.display_name = "Splintered Shield"
	broken_def.category = &"shield"
	broken_def.compatible_slots = [&"OFF_HAND"]
	broken_def.tags = [&"shield"]
	broken_def.repairable = false
	broken_def.base_durability = 10.0
	broken_def.base_market_value = 100
	broken_def.salvage_recipe_id = &"test_salvage_broken_shield"
	eq.definitions[broken_def.definition_id] = broken_def
	var broken_recipe := SalvageRecipe.new()
	broken_recipe.recipe_id = &"test_salvage_broken_shield"
	broken_recipe.definition_id = &"test_broken_shield"
	broken_recipe.outputs = {"wood": 1.0}
	eq.register_salvage_recipe(broken_recipe)
	var salvage_only := eq.add_instance(&"test_broken_shield", "household", 1, 1.0)
	eq.damage_item(salvage_only, 10.0)
	check(eq.mark_battlefield_item(salvage_only, "encounter_4"), "splintered private shield lost")
	check(eq.recover_item(salvage_only), "splintered private shield recovered")
	var broken_outcome := eq.inspect_recovered(salvage_only)
	check(broken_outcome == EquipmentManager.RECOVERY_SALVAGE_ONLY,
		"unrepairable broken item is SALVAGE_ONLY (%s)" % str(broken_outcome))
	check(eq.store_recovered(salvage_only) == false, "salvage-only item cannot be stored")
	var wood_before_salvage := float(eq.store["wood"])
	var registry_salvage := eq.salvage_item(salvage_only)
	check(bool(registry_salvage["ok"]) and int(registry_salvage["outputs"].get("wood", 0)) == 1,
		"salvage-only registry item salvaged for 1 wood")
	check(absf(float(eq.store["wood"]) - (wood_before_salvage + 1.0)) < 0.001, "registry salvage output enters the store once")
	check(eq.get_instance(salvage_only).owner_type == "government", "salvaged citizen item ownership transfers to government")
	var last_salvage: Dictionary = eq.salvage_history[eq.salvage_history.size() - 1]
	check(bool(last_salvage["ownership_changed"]) and str(last_salvage["owner_before"]) == "household:1",
		"salvage history records the ownership change and former owner")
	check(eq.invariant_violations().is_empty(), "equipment invariants hold after recovery and salvage")


# ------------------------------------------------------------------ 8. soldier identity and lifecycle

func test_soldier_identity_and_lifecycle() -> void:
	var world := make_world(8, false)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var eq: EquipmentManager = military.equipment
	society.treasury.season_label = "1 SPRING"
	var person: PersonData = society.persons[1]
	set_average(person)
	society.assign_job(1, &"woodcutter")
	var partner_id := person.partner_id
	var family_id := person.family_id
	var household_id := person.household_id
	var person_count := society.persons.size()
	var result := military.recruit_professional(1)
	check(bool(result["ok"]) and int(result["profile_id"]) > 0, "citizen recruited as professional soldier")
	check(society.persons.size() == person_count, "recruitment creates no second person record")
	check(society.persons[1].id == 1, "person identity unchanged")
	check(person.partner_id == partner_id and person.family_id == family_id
		and person.household_id == household_id, "family and household relationships intact")
	check(person.job_id == &"", "professional soldier released from civilian job")
	var profile := military.active_profile(1)
	check(profile != null and profile.service_type == MilitaryManager.PROFESSIONAL
		and profile.service_status == MilitaryManager.STATUS_ACTIVE_PROFESSIONAL,
		"active professional profile created")
	check(profile.civilian_job_id == &"woodcutter", "previous civilian job remembered for restoration")
	check(not society.assign_job(1, &"farmer"), "professional soldier cannot take a civilian job")
	check(has_history(profile, "service_transition") and has_history(profile, "service_started"),
		"service transition and start recorded in history")
	var event_ids := {}
	for entry in profile.history:
		event_ids[int(entry["event_id"])] = true
	check(event_ids.size() == profile.history.size(), "history event ids are unique")
	check(str(military.recruit_professional(1)["reason"]) == "already_in_service", "second professional recruitment rejected")
	check(str(military.mobilize_militia(1)["reason"]) == "already_in_service", "militia mobilization while professional rejected")
	check(military.professional_count() == 1 and military.militia_count() == 0, "at most one active service profile")
	# Failed recruitment has no partial effects
	var victim: PersonData = society.persons[6]
	set_average(victim)
	society.assign_job(6, &"farmer")
	victim.age = 12
	var profiles_before := military.profiles.size()
	var ledger_before := society.treasury.ledger.size()
	check(str(military.recruit_professional(6)["reason"]) == "age", "minor cannot be recruited")
	check(military.profiles.size() == profiles_before and victim.job_id == &"farmer"
		and society.treasury.ledger.size() == ledger_before, "failed recruitment changes nothing")
	victim.age = 25
	var drained := society.treasury.balance("treasury")
	society.treasury.transfer("treasury", "trader", drained, "test_drain")
	check(str(military.recruit_professional(6)["reason"]) == "insufficient_budget",
		"recruitment refused when treasury cannot pay a wage")
	check(military.profiles.size() == profiles_before and victim.job_id == &"farmer",
		"budget refusal leaves no profile or job change")
	society.treasury.transfer("trader", "treasury", drained, "test_refund")
	# Equipment custody through service
	var sword := eq.add_instance(&"weapon_sword", "government", 0, 1.0)
	check(military.assign_equipment(1, sword), "government sword issued to professional soldier")
	check(eq.get_instance(sword).owner_type == "government"
		and eq.get_instance(sword).custodian_person_id == 1, "issued item stays government-owned in soldier custody")
	check(military.start_leave(1), "professional soldier goes on leave")
	check(profile.service_status == MilitaryManager.STATUS_ON_LEAVE
		and profile.readiness_state == SoldierRules.READINESS_TEMPORARILY_UNAVAILABLE,
		"leave status and unavailable readiness")
	check(has_history(profile, "leave_started"), "leave start recorded in history")
	check(military.wage_for(profile) == roundi(3500 * 0.5), "leave pays half wage")
	check(military.end_leave(1), "leave ended")
	check(profile.service_status == MilitaryManager.STATUS_ACTIVE_PROFESSIONAL, "soldier back on active duty")
	check(has_history(profile, "leave_completed"), "leave completion recorded in history")
	check(bool(military.mobilize_militia(2)["ok"]), "citizen 2 mobilized as militia")
	check(military.start_leave(2) == false, "militia cannot take professional leave")
	check(military.end_leave(2) == false, "militia end_leave refused")
	check(military.demobilize_militia(2)["ok"], "citizen 2 demobilized")
	check(military.set_temporarily_unavailable(1, true), "soldier marked temporarily unavailable")
	check(profile.readiness_state == SoldierRules.READINESS_TEMPORARILY_UNAVAILABLE, "unavailable readiness while absent")
	check(military.set_temporarily_unavailable(1, false), "soldier available again")
	check(profile.service_status == MilitaryManager.STATUS_ACTIVE_PROFESSIONAL, "status restored after absence")
	var res := military.discharge_professional(1)
	check(bool(res["ok"]), "professional soldier discharged")
	check(profile.service_status == MilitaryManager.STATUS_DISCHARGED
		and profile.service_end_date != "", "discharged status and end date recorded")
	check(military.active_profile(1) == null, "no active profile after discharge")
	check(eq.get_instance(sword).item_status == EquipmentInstance.IN_STORAGE
		and eq.get_instance(sword).inventory_id == EquipmentManager.GOVERNMENT_ARMORY,
		"government equipment returns to the armory on discharge")
	check(person.job_id == &"woodcutter", "civilian occupation restored after discharge")
	check(has_history(profile, "service_ended"), "service end recorded in history")
	check(military.discharge_professional(1)["ok"] == false, "second discharge refused")
	var re := military.recruit_professional(1)
	check(bool(re["ok"]) and int(re["profile_id"]) != int(result["profile_id"]),
		"re-enlistment opens a new service period profile")
	check(society.persons.size() == person_count, "re-enlistment creates no duplicate person")
	check(str(military.retire_professional(1)["reason"]) == "not_eligible", "young soldier cannot retire")
	person.age = 60
	var retire := military.retire_professional(1)
	check(bool(retire["ok"]) and military.profile_of(1).service_status == MilitaryManager.STATUS_RETIRED,
		"older soldier retires")
	check(eq.invariant_violations().is_empty(), "equipment invariants hold after lifecycle operations")


# ------------------------------------------------------------------ 9. wages, morale, promotion, death

func test_wages_morale_promotion_and_death() -> void:
	var world := make_world(9, false)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var eq: EquipmentManager = military.equipment
	var person: PersonData = society.persons[1]
	set_average(person)
	check(bool(military.recruit_professional(1)["ok"]), "soldier recruited for wage test")
	var profile := military.active_profile(1)
	society.treasury.season_label = "1 SPRING"
	var house_before := society.treasury.balance("house_1")
	var treasury_before := society.treasury.balance("treasury")
	var summary := {"wages": 0}
	var paid := military.pay_season_wages(society.treasury, summary)
	check(paid == 3500 and int(summary["soldier_wages"]) == 3500, "professional wage paid in the season settlement")
	check(society.treasury.balance("house_1") == house_before + 3500, "wage reaches the soldier's household account")
	check(society.treasury.balance("treasury") == treasury_before - 3500, "wage leaves the treasury")
	var entry: Dictionary = society.treasury.ledger[society.treasury.ledger.size() - 1]
	check(str(entry["reason"]) == "soldier_wage" and str(entry["to"]) == "house_1", "wage recorded with reason soldier_wage")
	var ledger_count := society.treasury.ledger.size()
	military.pay_season_wages(society.treasury, summary)
	check(society.treasury.ledger.size() == ledger_count, "same season wage is never paid twice")
	society.treasury.transfer("treasury", "trader", society.treasury.balance("treasury"), "test_drain")
	society.treasury.season_label = "1 SUMMER"
	var house_before2 := society.treasury.balance("house_1")
	var summary2 := {"wages": 0}
	var paid2 := military.pay_season_wages(society.treasury, summary2)
	check(paid2 == 0 and profile.unpaid_wages == 3500, "empty treasury records unpaid wages")
	check(int(summary2.get("unpaid_soldier_wages", 0)) == 3500, "summary reports unpaid soldier wages")
	check(society.treasury.balance("house_1") == house_before2, "no money is created for unpaid wages")
	profile.condition["morale"] = 60.0
	military._season_condition(profile)
	check(profile.morale() < 60.0, "unpaid wages lower morale (%.1f)" % profile.morale())
	check(str(military.discharge_professional(1)["reason"]) == "unpaid_wages",
		"discharge refused while wages are unpaid and treasury is empty")
	check(military.active_profile(1) != null, "refused discharge keeps the profile active")
	society.treasury.transfer("trader", "treasury", 50000, "test_refund")
	society.treasury.season_label = "1 AUTUMN"
	var house_before3 := society.treasury.balance("house_1")
	var summary3 := {"wages": 0}
	var paid3 := military.pay_season_wages(society.treasury, summary3)
	check(paid3 == 7000 and profile.unpaid_wages == 0, "next season pays current wage plus arrears")
	check(society.treasury.balance("house_1") == house_before3 + 7000, "arrears reach the household once")
	check(int(summary3.get("soldier_wage_arrears", 0)) == 3500, "arrears reported separately")
	profile.condition["morale"] = 30.0
	military._season_condition(profile)
	check(profile.morale() > 30.0, "morale recovers once wages are paid (%.1f)" % profile.morale())
	# Promotion
	var promo_fail := military.promote(1)
	check(bool(promo_fail["ok"]) == false and str(promo_fail["reason"]) == "requirements",
		"promotion refused without experience and leadership")
	profile.military["military_experience"] = 70.0
	profile.military["leadership"] = 40.0
	profile.military["discipline"] = 50.0
	var promo := military.promote(1)
	check(bool(promo["ok"]) and int(promo["rank_index"]) == 1, "qualified soldier promoted to rank 1")
	check(military.wage_for(profile) == roundi(3500 * 1.25), "rank raises the wage by the policy multiplier")
	check(military.profiles.size() == 1 and society.persons.size() == 8, "promotion creates no new profile or person")
	profile.military["military_experience"] = 200.0
	profile.military["leadership"] = 60.0
	profile.military["discipline"] = 70.0
	check(bool(military.promote(1)["ok"]) and profile.rank_index == 2, "second promotion to rank 2")
	check(str(military.promote(1)["reason"]) == "max_rank", "promotion capped at the top rank")
	# Death: Society records death, Soldier System closes service and returns equipment
	var sword := eq.add_instance(&"weapon_sword", "government", 0, 1.0)
	check(military.assign_equipment(1, sword), "sword issued before death test")
	profile.unpaid_wages = 1000
	var died_ids: Array[int] = []
	military.soldier_died.connect(func(person_id: int) -> void: died_ids.append(person_id))
	var house_before4 := society.treasury.balance("house_1")
	var death_summary := {"deaths": 0}
	society._kill_person(person, death_summary)
	check(not person.alive and int(death_summary["deaths"]) == 1, "society records exactly one death")
	check(profile.service_status == MilitaryManager.STATUS_DIED and profile.service_end_date != "",
		"active service closed on death")
	check(military.active_profile(1) == null and military.active_count() == 0, "no active profile remains after death")
	check(eq.get_instance(sword).item_status == EquipmentInstance.IN_STORAGE
		and eq.get_instance(sword).inventory_id == EquipmentManager.GOVERNMENT_ARMORY,
		"equipment custody resolved through the armory on death")
	check(society.treasury.balance("house_1") == house_before4 + 1000 and profile.unpaid_wages == 0,
		"outstanding wages settled to the household on death")
	check(died_ids == [1], "soldier_died signal emitted once")
	check(has_history(profile, "died"), "death recorded in service history")
	var history_size := profile.history.size()
	military.on_person_died(1)
	check(profile.history.size() == history_size and int(death_summary["deaths"]) == 1,
		"repeated death notification creates no duplicate record")
	check(eq.invariant_violations().is_empty(), "equipment invariants hold after death handling")


# ------------------------------------------------------------------ 10. roles, skills, training

func test_roles_skills_and_training() -> void:
	var world := make_world(10, false)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var eq: EquipmentManager = military.equipment
	var person: PersonData = society.persons[1]
	set_average(person, 60.0, 60.0, 60.0)
	check(bool(military.recruit_professional(1)["ok"]), "soldier recruited for role test")
	var profile := military.active_profile(1)
	var eligibility := military.role_eligibility(1, &"role_infantry")
	check(not bool(eligibility["eligible"]), "fresh soldier is not yet eligible for infantry")
	check(eligibility["missing"].has("skill:general_training"), "missing general training reported")
	check(eligibility["missing"].has("equipment:MAIN_HAND"), "missing main-hand equipment reported")
	check(float(eligibility["suitability"]) > 0.0 and float(eligibility["suitability"]) <= 100.0,
		"suitability score within 0..100")
	var assign_fail := military.assign_role(1, &"role_infantry")
	check(bool(assign_fail["ok"]) == false and str(assign_fail["reason"]) == "ineligible",
		"ineligible role assignment refused")
	check(profile.assigned_role_id == &"", "refused role assignment leaves role empty")
	check(str(military.assign_role(1, &"role_unknown")["reason"]) == "unknown_role", "unknown role reported")
	var spear := eq.add_instance(&"weapon_spear", "government", 0, 1.0)
	check(military.assign_equipment(1, spear), "spear issued")
	eligibility = military.role_eligibility(1, &"role_infantry")
	check(not bool(eligibility["eligible"]) and eligibility["missing"] == ["skill:general_training"],
		"spear satisfies equipment but training is still missing")
	society.treasury.season_label = "1 SPRING"
	var treasury_before := society.treasury.balance("treasury")
	var trader_before := society.treasury.balance("trader")
	var start := military.start_training(1, &"training_basic_drill")
	check(bool(start["ok"]) and int(start["session_id"]) > 0, "basic drill started")
	check(society.treasury.balance("treasury") == treasury_before - 500
		and society.treasury.balance("trader") == trader_before + 500, "training cost paid to the external trader")
	var cost_entry: Dictionary = society.treasury.ledger[society.treasury.ledger.size() - 1]
	check(str(cost_entry["reason"]) == "training_cost", "training cost recorded in the ledger")
	check(str(military.start_training(1, &"training_fitness")["reason"]) == "already_training",
		"a soldier cannot attend two programs at once")
	check(profile.readiness_state == SoldierRules.READINESS_TRAINING, "readiness is TRAINING while drilling")
	check(profile.fatigue() >= 20.0, "training adds fatigue")
	var session: TrainingSession = military.sessions[int(start["session_id"])]
	military.advance(0.0)
	check(session.elapsed_seconds == 0.0, "paused time (0 delta) does not advance training")
	military.advance(20.0)
	check(absf(session.elapsed_seconds - 20.0) < 0.001 and session.status == TrainingSession.IN_PROGRESS,
		"training advances with simulation seconds")
	military.advance(20.0)
	check(session.status == TrainingSession.COMPLETED and session.applied, "training completes at its duration")
	check(military.skill_level(profile, &"general_training") == 2, "basic drill raises general training to level 2")
	check(military.skill_level(profile, &"discipline_training") == 1, "basic drill raises discipline training to level 1")
	var xp_after := SoldierRules.skill_xp(profile, &"general_training")
	var history_count := profile.history.size()
	military.advance(1000.0)
	check(military.skill_level(profile, &"general_training") == 2
		and absf(SoldierRules.skill_xp(profile, &"general_training") - xp_after) < 0.001,
		"completed training rewards are applied exactly once")
	check(profile.history.size() == history_count, "completed training adds no duplicate history")
	check(profile.training_state == &"IDLE" and profile.active_training_id == -1, "soldier idle after training")
	eligibility = military.role_eligibility(1, &"role_infantry")
	check(bool(eligibility["eligible"]), "spear plus basic drill makes the soldier eligible for infantry")
	var assign_ok := military.assign_role(1, &"role_infantry")
	check(bool(assign_ok["ok"]) and profile.assigned_role_id == &"role_infantry", "infantry role assigned")
	check(has_history(profile, "role_changed"), "role change recorded in history")
	var perf := military.performance(1)
	check(float(perf["role_suitability"]) > 0.0, "role suitability becomes a positive derived value")
	eligibility = military.role_eligibility(1, &"role_archer")
	check(not bool(eligibility["eligible"]) and eligibility["missing"].has("skill:equipment_handling"),
		"archer role reports missing equipment handling skill")
	check(eligibility["missing"].has("equipment:MAIN_HAND"), "archer role reports wrong weapon tag (spear is not ranged)")
	# Militia training limits and pause/cancel
	check(bool(military.mobilize_militia(2)["ok"]), "citizen 2 mobilized for training limit test")
	check(str(military.start_training(2, &"training_command")["reason"]) == "service_type_not_eligible",
		"militia cannot attend the professional leadership course")
	var militia_start := military.start_training(2, &"training_basic_drill")
	check(bool(militia_start["ok"]), "militia can attend basic drill")
	check(military.pause_training(int(militia_start["session_id"])), "training can be paused")
	var paused_session: TrainingSession = military.sessions[int(militia_start["session_id"])]
	var paused_elapsed := paused_session.elapsed_seconds
	military.advance(30.0)
	check(absf(paused_session.elapsed_seconds - paused_elapsed) < 0.001, "paused training does not progress")
	check(military.cancel_training(int(militia_start["session_id"])), "paused training can be cancelled")
	check(paused_session.status == TrainingSession.CANCELLED
		and military.profiles[2].active_training_id == -1, "cancelled training frees the soldier")
	check(military.skill_level(military.active_profile(2), &"general_training") == 0,
		"cancelled training awards no skill")
	# Readiness states
	var prof1 := military.active_profile(1)
	prof1.condition["fatigue"] = 90.0
	check(str(military.start_training(1, &"training_fitness")["reason"]) == "too_fatigued",
		"exhausted soldier cannot start training")
	military._recompute_readiness(prof1)
	check(prof1.readiness_state == SoldierRules.READINESS_RESTING, "fatigue 80+ puts the soldier in RESTING readiness")
	prof1.condition["fatigue"] = 55.0
	military._recompute_readiness(prof1)
	check(prof1.readiness_state == SoldierRules.READINESS_READY_WITH_LIMITATIONS,
		"fatigue 55 gives READY_WITH_LIMITATIONS")
	prof1.condition["fatigue"] = 10.0
	military._recompute_readiness(prof1)
	check(prof1.readiness_state == SoldierRules.READINESS_READY, "rested equipped soldier is READY")
	# Skill progression is bounded
	military.add_skill_xp(prof1, &"general_training", 100000.0)
	check(military.skill_level(prof1, &"general_training") == military.skills[&"general_training"].max_level,
		"skill level is bounded by the definition maximum")
	check(eq.invariant_violations().is_empty(), "equipment invariants hold after training and roles")


# ------------------------------------------------------------------ 11. season integration (exit criterion)

func test_season_integration() -> void:
	var a := make_world(11, false)
	var b := make_world(11, false)
	for world in [a, b]:
		var society: PopulationManager = world["society"]
		for person in society.persons.values():
			set_average(person)
			society.assign_job(person.id, &"")
		society.assign_job(1, &"woodcutter")
		society.assign_job(2, &"woodcutter")
		society.treasury.season_label = "1 SPRING"
	var society_a: PopulationManager = a["society"]
	var society_b: PopulationManager = b["society"]
	var military_a: MilitaryManager = a["military"]
	var military_b: MilitaryManager = b["military"]
	check(bool(military_a.recruit_professional(1)["ok"]), "village A recruits a woodcutter as a professional soldier")
	check(society_a.persons[1].job_id == &"" and society_b.persons[1].job_id == &"woodcutter",
		"recruited woodcutter leaves civilian work only in village A")
	var summary_a := society_a.process_season("SPRING", 1)
	var summary_b := society_b.process_season("SPRING", 1)
	var wood_a := float(summary_a["production"].get("wood", 0.0))
	var wood_b := float(summary_b["production"].get("wood", 0.0))
	check(wood_a < wood_b - 1.0, "recruiting the best woodcutter measurably lowers wood output (%.1f vs %.1f)" % [wood_a, wood_b])
	check(int(summary_a.get("soldiers_active", 0)) == 1 and int(summary_a.get("soldier_wages", 0)) == 3500,
		"season settlement paid the soldier wage")
	check(int(summary_b.get("soldier_wages", 0)) == 0 and military_b.active_count() == 0,
		"village B pays no soldier wage")
	check(military_a.professional_count() == 1, "village A keeps one active professional soldier")
	var profile_a := military_a.active_profile(1)
	check(profile_a.seasons_served == 1 and profile_a.military_attr("military_experience") > 0.0,
		"soldier gains experience each season")
	check(SoldierRules.skill_xp(profile_a, &"general_training") > 0.0
		and SoldierRules.skill_xp(profile_a, &"physical_conditioning") > 0.0,
		"service training progresses military skills over a season")
	var exp_before := profile_a.military_attr("military_experience")
	var history_before := profile_a.history.size()
	military_a.process_season("SPRING", 1, {})
	check(profile_a.military_attr("military_experience") == exp_before and profile_a.history.size() == history_before,
		"same season is not applied twice to a soldier")
	# Militia mobilization halves civilian output of the mobilized citizen
	var c := make_world(11, false)
	var society_c: PopulationManager = c["society"]
	for person in society_c.persons.values():
		set_average(person)
		society_c.assign_job(person.id, &"")
	society_c.assign_job(1, &"woodcutter")
	society_c.assign_job(2, &"woodcutter")
	society_c.treasury.season_label = "1 SPRING"
	var military_c: MilitaryManager = c["military"]
	check(bool(military_c.mobilize_militia(1)["ok"]), "village C mobilizes woodcutter 1 as militia")
	check(society_c.persons[1].job_id == &"woodcutter", "militia keeps the civilian job record")
	var summary_c := society_c.process_season("SPRING", 1)
	var wood_c := float(summary_c["production"].get("wood", 0.0))
	check(wood_c < wood_b and wood_c > wood_a, "militia mobilization lowers but does not remove civilian wood output (%.1f)" % wood_c)
	check(military_c.active_profile(1).seasons_served == 1, "militia served one season")
	check(military_c.set_simulation_mode(1, MilitaryManager.DISTANT_SIMULATION), "soldier switched to distant simulation")
	check(society_c.persons[1].id == 1 and military_c.active_profile(1).person_id == 1,
		"simulation mode switch preserves identity")
	society_c.process_season("SUMMER", 1)
	check(military_c.active_profile(1).seasons_served == 2
		and military_c.active_profile(1).simulation_mode == MilitaryManager.DISTANT_SIMULATION,
		"distant simulation continues the same service state")
	# Death hook inside the season settlement releases service and equipment
	var d := make_world(13, false)
	var society_d: PopulationManager = d["society"]
	var military_d: MilitaryManager = d["military"]
	for person in society_d.persons.values():
		set_average(person)
		society_d.assign_job(person.id, &"")
	society_d.treasury.season_label = "1 SPRING"
	check(bool(military_d.recruit_professional(1)["ok"]), "soldier recruited in village D")
	var sword_d := military_d.equipment.add_instance(&"weapon_sword", "government", 0, 1.0)
	check(military_d.assign_equipment(1, sword_d), "sword issued in village D")
	society_d.persons[1].age = 100
	society_d.persons[1].attributes["resilience"] = 1
	# Deterministic death through the Society death path during the season.
	society_d._kill_person(society_d.persons[1], {"deaths": 0})
	check(military_d.active_profile(1) == null
		and military_d.profile_of(1).service_status == MilitaryManager.STATUS_DIED,
		"death during the game closes active service")
	check(military_d.equipment.get_instance(sword_d).item_status == EquipmentInstance.IN_STORAGE,
		"death returns government equipment to storage")
	check(military_d.equipment.invariant_violations().is_empty(), "equipment invariants hold after season integration")


# ------------------------------------------------------------------ 12. save / load round trip

func test_save_load_roundtrip() -> void:
	var world := make_world(12, false)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var eq: EquipmentManager = military.equipment
	for person in society.persons.values():
		set_average(person)
	society.treasury.season_label = "1 SPRING"
	eq.store["iron"] = 10.0
	eq.store["wood"] = 20.0
	eq.store["cloth"] = 4.0
	eq.store["leather"] = 4.0
	check(bool(military.recruit_professional(1)["ok"]), "soldier 1 recruited")
	var sword := eq.add_instance(&"weapon_sword", "government", 0, 0.9)
	var gambeson := eq.add_instance(&"armor_gambeson", "government", 0, 0.85)
	check(military.assign_equipment(1, sword) and military.assign_equipment(1, gambeson), "soldier 1 equipped")
	military.start_training(1, &"training_basic_drill")
	military.advance(40.0)
	check(bool(military.assign_role(1, &"role_infantry")["ok"]), "soldier 1 assigned infantry role")
	society.treasury.transfer("treasury", "house_2", 5000, "test_grant")
	var club := eq.purchase_for_household(2, &"weapon_club")
	eq.authorize_service_use(club, true)
	check(bool(military.mobilize_militia(2)["ok"]), "militia 2 mobilized")
	check(military.assign_equipment(2, club), "militia 2 equipped with private club")
	society.process_season("SPRING", 1)
	# Production: completed, running, waiting
	var job_done := eq.queue_job(&"recipe_weapon_club", &"woodworking")
	eq.advance(20.0)
	var old_sword := eq.add_instance(&"weapon_sword", "government", 0, 0.8)
	eq.damage_item(old_sword, 50.0)
	var repair_done_res := eq.request_repair(old_sword, &"general_repair")
	eq.advance(25.0)
	var job_running := eq.queue_job(&"recipe_weapon_spear", &"woodworking")
	eq.advance(10.0)
	var old_mail := eq.add_instance(&"armor_mail", "government", 0, 0.8)
	eq.damage_item(old_mail, 30.0)
	var repair_running_res := eq.request_repair(old_mail, &"general_repair")
	eq.advance(5.0)
	eq.store["wood"] = 0.0
	var job_waiting := eq.queue_job(&"recipe_weapon_club", &"woodworking", true)
	check(job_done > 0 and job_running > 0 and job_waiting > 0, "three production jobs created")
	check(bool(repair_done_res["ok"]) and bool(repair_running_res["ok"]), "two repair orders created")
	# Recovery states
	var rec_inspected := eq.add_instance(&"weapon_spear", "government", 0, 1.0)
	eq.mark_battlefield_item(rec_inspected, "encounter_1")
	eq.recover_item(rec_inspected)
	eq.inspect_recovered(rec_inspected)
	eq.store_recovered(rec_inspected)
	var rec_battlefield := eq.add_instance(&"weapon_club", "government", 0, 1.0)
	eq.mark_battlefield_item(rec_battlefield, "encounter_1")
	# Salvage history
	var salvaged := eq.add_instance(&"helmet_iron", "government", 0, 1.0)
	eq.damage_item(salvaged, 45.0)
	eq.salvage_item(salvaged)
	eq.create_template(&"template_test", "Test Template", {&"MAIN_HAND": &"weapon_spear"})
	check(eq.invariant_violations().is_empty(), "source state is invariant-clean before saving")
	# JSON round trip into a fresh world
	var society_json := JSON.stringify(society.to_dict())
	var military_json := JSON.stringify(military.to_dict())
	var copy := make_world(99, false)
	var copy_society: PopulationManager = copy["society"]
	var copy_military: MilitaryManager = copy["military"]
	var copy_eq: EquipmentManager = copy_military.equipment
	copy_society.from_dict(JSON.parse_string(society_json))
	copy_military.from_dict(JSON.parse_string(military_json))
	check(copy_eq.instances.size() == eq.instances.size(), "all equipment instances preserved through JSON save/load")
	var instances_ok := true
	for instance_id in eq.instances:
		var original: EquipmentInstance = eq.instances[instance_id]
		var restored: EquipmentInstance = copy_eq.instances.get(instance_id)
		if restored == null:
			instances_ok = false
			continue
		if original.definition_id != restored.definition_id or original.owner_type != restored.owner_type \
				or original.owner_id != restored.owner_id \
				or original.custodian_person_id != restored.custodian_person_id \
				or original.inventory_id != restored.inventory_id or original.item_status != restored.item_status:
			instances_ok = false
		if absf(original.current_durability - restored.current_durability) > 0.001 \
				or absf(original.maximum_durability - restored.maximum_durability) > 0.001 \
				or absf(original.quality - restored.quality) > 0.001:
			instances_ok = false
		if original.repair_history.size() != restored.repair_history.size() \
				or original.production_batch_id != restored.production_batch_id \
				or original.service_use_authorized != restored.service_use_authorized:
			instances_ok = false
	check(instances_ok, "instance ids, durability, quality, ownership, custody, status and history preserved")
	var loadout_ok := true
	for person_id in [1, 2]:
		var a: EquipmentLoadout = eq.get_loadout(person_id)
		var b: EquipmentLoadout = copy_eq.get_loadout(person_id)
		if a == null or b == null:
			loadout_ok = false
			continue
		if a.assigned_instances != b.assigned_instances or a.source_template_id != b.source_template_id \
				or a.validation_state != b.validation_state or a.missing_slots != b.missing_slots:
			loadout_ok = false
	check(loadout_ok, "individual loadouts preserved (slots, template, validation)")
	check(copy_military.profiles.size() == military.profiles.size(), "all service profiles preserved")
	var profiles_ok := true
	for profile_id in military.profiles:
		var a: SoldierServiceProfile = military.profiles[profile_id]
		var b: SoldierServiceProfile = copy_military.profiles.get(profile_id)
		if b == null or not profile_matches(a, b):
			profiles_ok = false
	check(profiles_ok, "profiles, skills, military attributes, conditions and history preserved")
	check(copy_military.active_by_person == military.active_by_person, "active service mapping preserved")
	var jobs_ok := true
	for job_id in eq.jobs:
		var a: ProductionJob = eq.jobs[job_id]
		var b: ProductionJob = copy_eq.jobs.get(job_id)
		if b == null or a.status != b.status or a.output_instance_id != b.output_instance_id \
				or a.output_created != b.output_created or absf(a.progress - b.progress) > 0.001:
			jobs_ok = false
	check(jobs_ok, "production jobs, progress and outputs preserved")
	var repairs_ok := true
	for repair_id in eq.repairs:
		var a: RepairOrder = eq.repairs[repair_id]
		var b: RepairOrder = copy_eq.repairs.get(repair_id)
		if b == null or a.status != b.status or a.applied != b.applied \
				or absf(a.durability_after - b.durability_after) > 0.001 or absf(a.progress - b.progress) > 0.001:
			repairs_ok = false
	check(repairs_ok, "repair orders, progress and applied flags preserved")
	var recovery_ok := eq.recovery.size() == copy_eq.recovery.size()
	for instance_id in eq.recovery:
		var a: Dictionary = eq.recovery[instance_id]
		var b: Dictionary = copy_eq.recovery.get(instance_id, {})
		if b.is_empty() or a["status"] != b.get("status") or bool(a["stored"]) != bool(b.get("stored", false)):
			recovery_ok = false
	check(recovery_ok, "recovery registry preserved")
	check(copy_eq.salvage_history.size() == eq.salvage_history.size(), "salvage history preserved")
	check(copy_eq.store == eq.store, "government workshop store preserved")
	check(copy_eq.templates.has(&"template_test") and copy_eq.templates.size() == eq.templates.size(),
		"custom templates preserved alongside loaded templates")
	var load_violations := copy_eq.invariant_violations()
	if not load_violations.is_empty():
		print("  load violations: ", load_violations)
	check(load_violations.is_empty(), "equipment invariants hold after load")
	# Post-load guards: no double effects
	var done_output: int = int(copy_eq.jobs[job_done].output_instance_id)
	copy_eq.advance(1000.0)
	var instances_after_all := copy_eq.instances.size()
	copy_eq.advance(1000.0)
	check(copy_eq.instances.size() == instances_after_all, "completed job creates no second output after load")
	check(int(copy_eq.jobs[job_done].output_instance_id) == done_output and copy_eq.instances.has(done_output),
		"completed job keeps its original single output after load")
	check(copy_eq.get_instance(old_sword).repair_history.size() == 1, "completed repair is not applied twice after load")
	check(copy_eq.salvage_item(salvaged)["ok"] == false, "salvaged item cannot be salvaged again after load")
	check(copy_eq.store_recovered(rec_inspected) == false, "stored recovered item cannot be stored twice after load")
	check(copy_eq.recover_item(rec_battlefield) == true and copy_eq.recover_item(rec_battlefield) == false,
		"battlefield recovery still works once after load")
	var max_id := 0
	for instance_id in copy_eq.instances:
		max_id = maxi(max_id, int(instance_id))
	var new_id := copy_eq.add_instance(&"weapon_club", "government", 0, 0.9)
	check(new_id > max_id, "instance id counter continues after load (no id reuse)")
	var copy_profile := copy_military.active_profile(1)
	var exp_after_load := copy_profile.military_attr("military_experience")
	var history_after_load := copy_profile.history.size()
	copy_society.treasury.season_label = "1 SPRING"
	check(copy_military.pay_season_wages(copy_society.treasury, {}) == 0,
		"wages for an already paid season are not paid twice after load")
	copy_military.process_season("SPRING", 1, {})
	check(copy_profile.military_attr("military_experience") == exp_after_load
		and copy_profile.history.size() == history_after_load,
		"already processed season is not applied twice after load")
	var xp_after_load := SoldierRules.skill_xp(copy_profile, &"general_training")
	copy_military.advance(500.0)
	check(absf(SoldierRules.skill_xp(copy_profile, &"general_training") - xp_after_load) < 0.001,
		"completed training rewards are not applied twice after load")
	check(copy_military.active_profile(1).person_id == 1 and copy_society.persons.has(1),
		"loaded profile still references the existing Society person")


func _init() -> void:
	test_equipment_core()
	test_templates_and_loadouts()
	test_performance_and_attributes()
	test_production_jobs()
	test_citizen_equipment_and_militia()
	test_wear_and_repair()
	test_recovery_and_salvage()
	test_soldier_identity_and_lifecycle()
	test_wages_morale_promotion_and_death()
	test_roles_skills_and_training()
	test_season_integration()
	test_save_load_roundtrip()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
