extends SceneTree
## Character Behaviour System §5-§6 (S11) checks: call to arms and militia eligibility,
## items -> role and combat values, weapon/shield/armour tables and combat formulas, morale
## and fleeing/rallying, down/wounds/death/scar, orders/stances/squads/formations, guard
## building training (places, cap, cost, instructor, decay, drill day), and save/load during
## a fight.
## Run: godot --headless --path . --script res://tests/test_s11_combat_training.gd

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


func close(a: float, b: float, eps: float = 0.001) -> bool:
	return absf(a - b) <= eps


func make_world(seed_value: int = 1, season: String = "SPRING", with_store: bool = true) -> Dictionary:
	var society := PopulationManager.new()
	society.setup(seed_value, true)
	society.begin_season(season, 1)
	var behaviour := BehaviourManager.new()
	behaviour.setup(society, seed_value)
	society.attach_behaviour(behaviour)
	var military := MilitaryManager.new()
	military.setup(society, seed_value, with_store)
	var training := TrainingManager.new()
	training.setup(society, military)
	society.attach_training(training)
	var combat := CombatManager.new()
	combat.setup(society, military, behaviour, seed_value)
	combat.training = training
	society.attach_combat(combat)
	return {"society": society, "behaviour": behaviour, "military": military,
		"training": training, "combat": combat}


func free_world(world: Dictionary) -> void:
	for key in ["combat", "training", "military", "behaviour", "society"]:
		var node = world.get(key)
		if node != null:
			node.free()


func give_equipment(world: Dictionary, person_id: int, definition_id: StringName) -> int:
	var military: MilitaryManager = world["military"]
	var instance_id := military.equipment.add_instance(definition_id, "government", 0)
	if instance_id < 0:
		return -1
	if not military.assign_equipment(person_id, instance_id):
		return -1
	return instance_id


func unequip(world: Dictionary, person_id: int, slot: StringName) -> bool:
	var military: MilitaryManager = world["military"]
	return military.unassign_equipment(person_id, slot)


func give_tool(world: Dictionary, person_id: int, tool_id: StringName) -> bool:
	var society: PopulationManager = world["society"]
	var person: PersonData = society.persons[person_id]
	var inst := society.grant_item(person.household_id, tool_id)
	if inst < 0:
		return false
	return society.assign_tool(person_id, inst)


func set_attrs(person: PersonData, overrides: Dictionary) -> void:
	for key in overrides:
		person.attributes[key] = overrides[key]


func make_children_except(society: PopulationManager, keep: Array) -> void:
	for pid in society.persons:
		if keep.has(int(pid)):
			continue
		society.persons[pid].age = 10
		society.persons[pid].pregnant = false


func run_until_resolved(combat: CombatManager, max_seconds: float = 120.0) -> Dictionary:
	var elapsed := 0.0
	while combat.active_encounter_id >= 0 and elapsed < max_seconds:
		combat.advance(0.25)
		elapsed += 0.25
	return combat.active_encounter()


func last_encounter(combat: CombatManager) -> Dictionary:
	var ids: Array = []
	for key in combat.encounters:
		ids.append(int(key))
	ids.sort()
	if ids.is_empty():
		return {}
	return combat.encounters[ids[ids.size() - 1]]


# ------------------------------------------------------------------ 1. catalog and formulas

func test_catalog_and_rules() -> void:
	var world := make_world(1)
	var combat: CombatManager = world["combat"]
	var training: TrainingManager = world["training"]
	var policy: CombatPolicy = combat.policy
	check(combat.weapons.size() == 13, "13 weapon profiles load from resources")
	check(combat.shields.size() == 5, "5 shield profiles load")
	check(combat.armors.size() == 8, "8 armour profiles (6 body + helmet + kettle hat) load")
	check(training.courses.size() == 7, "7 training courses load")
	check(training.buildings.size() == 3, "3 guard building levels load")
	check(combat.weapon_by_definition.get(&"weapon_sword") == &"sword"
		and combat.weapon_by_definition.get(&"tool_axe") == &"work_tool"
		and combat.weapon_by_definition.get(&"weapon_bow") == &"bow", "equipment and tool ids map to weapon profiles")
	check(combat.shield_by_definition.get(&"shield_wooden") == &"round"
		and combat.armor_by_definition.get(&"armor_gambeson") == &"gambeson"
		and combat.armor_by_definition.get(&"armor_mail") == &"chainmail"
		and combat.armor_by_definition.get(&"helmet_iron") == &"helmet", "equipment ids map to shield and armour profiles")

	# Weapon table (§5.4).
	var fists: WeaponProfile = combat.weapons[&"fists"]
	check(fists.damage == 5.0 and fists.reach == 0.7 and fists.attack_seconds == 1.2 and fists.clip == &"SLASH", "fists: 5 / 0.7 m / 1.2 s / SLASH")
	var tool: WeaponProfile = combat.weapons[&"work_tool"]
	check(tool.damage == 10.0 and tool.reach == 1.3 and tool.attack_seconds == 1.6 and tool.clip == &"OVERHEAD", "work tool: 10 / 1.3 m / 1.6 s / OVERHEAD")
	var dagger: WeaponProfile = combat.weapons[&"dagger"]
	check(dagger.damage == 10.0 and dagger.reach == 0.8 and dagger.attack_seconds == 0.9, "dagger: 10 / 0.8 m / 0.9 s")
	var sword: WeaponProfile = combat.weapons[&"sword"]
	check(sword.damage == 18.0 and sword.reach == 1.2 and sword.attack_seconds == 1.2 and sword.clip == &"SLASH", "sword: 18 / 1.2 m / 1.2 s / SLASH")
	var axe: WeaponProfile = combat.weapons[&"axe"]
	check(axe.damage == 20.0 and axe.reach == 1.1 and axe.attack_seconds == 1.4 and axe.clip == &"OVERHEAD", "axe: 20 / 1.1 m / 1.4 s / OVERHEAD")
	var mace: WeaponProfile = combat.weapons[&"mace"]
	check(mace.damage == 17.0 and mace.armour_pierce == 0.3 and mace.reach == 1.1 and mace.attack_seconds == 1.4, "mace: 17, ignores 30% of armour")
	var flail: WeaponProfile = combat.weapons[&"flail"]
	check(flail.damage == 19.0 and flail.shield_block_multiplier == 0.5 and flail.attack_seconds == 1.7, "flail: 19, halves shield block")
	var spear: WeaponProfile = combat.weapons[&"spear"]
	check(spear.damage == 16.0 and spear.reach == 2.2 and spear.charge_multiplier == 1.5 and spear.clip == &"THRUST", "spear: 16 / 2.2 m / x1.5 vs charging animals")
	var halberd: WeaponProfile = combat.weapons[&"halberd"]
	check(halberd.damage == 24.0 and halberd.reach == 2.2 and halberd.attack_seconds == 1.9 and halberd.two_handed, "halberd: 24 / 2.2 m / 1.9 s / two hands")
	var greatsword: WeaponProfile = combat.weapons[&"greatsword"]
	check(greatsword.damage == 28.0 and greatsword.reach == 1.6 and greatsword.attack_seconds == 2.0 and greatsword.two_handed, "greatsword: 28 / 1.6 m / 2.0 s / two hands")
	var javelin: WeaponProfile = combat.weapons[&"javelin"]
	check(javelin.damage == 20.0 and javelin.reach == 18.0 and javelin.attack_seconds == 2.5 and javelin.ammo == 3 and javelin.clip == &"THROW", "javelin: 20 / 18 m / 2.5 s / 3 carried")
	var bow: WeaponProfile = combat.weapons[&"bow"]
	check(bow.damage == 14.0 and bow.reach == 30.0 and bow.attack_seconds == 2.5 and bow.ammo == 20 and bow.clip == &"SHOOT_BOW", "bow: 14 / 30 m / 2.5 s / 20 arrows")
	var crossbow: WeaponProfile = combat.weapons[&"crossbow"]
	check(crossbow.damage == 24.0 and crossbow.reach == 28.0 and crossbow.attack_seconds == 4.5 and crossbow.ammo == 16 and crossbow.armour_pierce == 0.3, "crossbow: 24 / 28 m / 4.5 s / 16 bolts / ignores 30% armour")

	# Shields (§5.4).
	var buckler: ShieldProfile = combat.shields[&"buckler"]
	check(buckler.block == 0.15 and buckler.speed_penalty == 0.0, "buckler: 15% block, no penalty")
	var round_shield: ShieldProfile = combat.shields[&"round"]
	check(round_shield.block == 0.25 and round_shield.speed_penalty == 0.03, "round shield: 25% block, 3% penalty")
	var heater: ShieldProfile = combat.shields[&"heater"]
	check(heater.block == 0.28 and heater.speed_penalty == 0.03, "heater: 28% block, 3% penalty")
	var kite: ShieldProfile = combat.shields[&"kite"]
	check(kite.block == 0.35 and kite.speed_penalty == 0.06, "kite: 35% block, 6% penalty")
	var tower: ShieldProfile = combat.shields[&"tower"]
	check(tower.block == 0.45 and tower.speed_penalty == 0.12 and tower.missile_block == 0.65, "tower: 45% block (65% vs missiles), 12% penalty")

	# Body armour and helmet (§5.4).
	check(combat.armors[&"gambeson"].protection == 0.15 and combat.armors[&"gambeson"].speed_penalty == 0.02, "gambeson: 15% / 2%")
	check(combat.armors[&"leather"].protection == 0.20 and combat.armors[&"leather"].speed_penalty == 0.03, "leather: 20% / 3%")
	check(combat.armors[&"brigandine"].protection == 0.35 and combat.armors[&"brigandine"].speed_penalty == 0.07, "brigandine: 35% / 7%")
	check(combat.armors[&"chainmail"].protection == 0.40 and combat.armors[&"chainmail"].speed_penalty == 0.10, "chainmail: 40% / 10%")
	check(combat.armors[&"scale"].protection == 0.45 and combat.armors[&"scale"].speed_penalty == 0.12, "scale: 45% / 12%")
	check(combat.armors[&"plate"].protection == 0.55 and combat.armors[&"plate"].speed_penalty == 0.16, "plate: 55% / 16%")
	check(combat.armors[&"helmet"].protection == 0.08 and combat.armors[&"helmet"].speed_penalty == 0.01 and combat.armors[&"helmet"].slot == &"HEAD", "helmet: +8% protection, +1% penalty")

	# Roles from carried items (§5.3).
	check(CombatRules.role_for(&"bow", false) == CombatRules.ROLE_ARCHER
		and CombatRules.role_for(&"crossbow", false) == CombatRules.ROLE_ARCHER, "bow or crossbow -> Archer")
	check(CombatRules.role_for(&"javelin", false) == CombatRules.ROLE_SKIRMISHER, "javelin -> Skirmisher")
	check(CombatRules.role_for(&"spear", true) == CombatRules.ROLE_SPEARMAN
		and CombatRules.role_for(&"halberd", false) == CombatRules.ROLE_SPEARMAN, "spear or halberd -> Spearman")
	for weapon_id in [&"sword", &"axe", &"mace", &"flail"]:
		check(CombatRules.role_for(weapon_id, true) == CombatRules.ROLE_SHIELD_FIGHTER, "%s with shield -> Shield fighter" % weapon_id)
		check(CombatRules.role_for(weapon_id, false) == CombatRules.ROLE_ASSAULT_FIGHTER, "%s without shield -> Assault fighter" % weapon_id)
	check(CombatRules.role_for(&"greatsword", false) == CombatRules.ROLE_ASSAULT_FIGHTER
		and CombatRules.role_for(&"greatsword", true) == CombatRules.ROLE_ASSAULT_FIGHTER, "greatsword -> Assault fighter")
	check(CombatRules.role_for(&"work_tool", false) == CombatRules.ROLE_MILITIA
		and CombatRules.role_for(&"fists", false) == CombatRules.ROLE_MILITIA, "work tool or nothing -> Militia")
	check(CombatRules.skill_for_weapon(bow) == CombatRules.SKILL_ARCHERY and CombatRules.skill_for_weapon(sword) == CombatRules.SKILL_MELEE, "bow uses Archery, hand weapons use Melee")

	# Combat formulas (§5.5).
	check(close(CombatRules.hit_chance(0.0, 0.0, policy), 0.65), "hit chance equal skill = 0.65")
	check(close(CombatRules.hit_chance(100.0, 0.0, policy), 0.95), "hit chance clamps at 0.95")
	check(close(CombatRules.hit_chance(0.0, 100.0, policy), 0.15), "hit chance clamps at 0.15")
	check(close(CombatRules.hit_chance(50.0, 25.0, policy), 0.65 + 25.0 / 200.0), "hit chance +1 per 8 skill difference")
	check(close(CombatRules.hit_chance(0.0, 0.0, policy, true), 0.65 * 0.75), "loose formation reduces missile hits by 25%")
	check(close(CombatRules.block_chance(0.25, 0.0, policy), 0.125), "round shield block = 0.25 x 0.5 with no Defence")
	check(close(CombatRules.block_chance(0.25, 100.0, policy), 0.25), "Defence 100 doubles shield block")
	check(close(CombatRules.block_chance(0.25, 0.0, policy, true), 0.275), "shield wall adds +15% block")
	check(close(CombatRules.block_chance(0.45, 0.0, policy, true), 0.375), "tower shield in shield wall = 0.375")
	check(close(CombatRules.total_protection(0.55, 0.08, policy), 0.63), "plate + helmet = 63%")
	check(close(CombatRules.total_protection(0.60, 0.08, policy), 0.65), "total protection is capped at 65%")
	var expected_damage := 18.0 * (0.7 + 50.0 / 167.0) * 1.0 * 1.0 * (1.0 - 0.15) * (1.0 - 50.0 / 500.0)
	check(close(CombatRules.damage(18.0, 50.0, 1.0, 1.0, 0.15, 50.0, policy), expected_damage), "damage formula: weapon x strength x quality x condition x (1-protection) x (1-resilience/500)")
	check(close(CombatRules.effective_protection(0.40, mace), 0.28), "mace ignores 30% of armour")
	check(close(CombatRules.effective_protection(0.40, sword), 0.40), "sword uses the full protection")
	var charge_hit := CombatRules.damage(16.0, 50.0, 1.0, 1.0, 0.0, 50.0, policy, true, spear.charge_multiplier)
	check(close(charge_hit, CombatRules.damage(16.0, 50.0, 1.0, 1.0, 0.0, 50.0, policy) * 1.5), "spear deals x1.5 against charging animals")
	check(close(CombatRules.move_speed(100.0, 0.0, policy), 1.7 * 1.2), "move speed = base x (0.8 + Speed/250)")
	check(close(CombatRules.move_speed(100.0, 0.03, policy), 1.7 * 1.2 * 0.97), "gear penalty slows movement")
	check(close(CombatRules.move_speed(100.0, 0.0, policy, CombatRules.FORMATION_SHIELD_WALL), 1.7 * 1.2 * 0.6), "shield wall -40% speed")
	check(close(CombatRules.starting_morale(70.0, 50.0, policy), 40.0 + 0.3 * 70.0 + 0.2 * 50.0), "starting morale = 40 + 0.3 spirit + 0.2 discipline")
	check(close(CombatRules.death_chance(false, false, policy), 0.35), "death chance 35%")
	check(close(CombatRules.death_chance(true, false, policy), 0.15), "healer lowers death chance by 20")
	check(close(CombatRules.death_chance(false, true, policy), 0.25), "body armour lowers death chance by 10")
	check(close(CombatRules.death_chance(true, true, policy), 0.05), "healer + armour reaches the 5% floor")
	check(close(CombatRules.course_gain(50.0, 0.0, 30.0), 20.0), "course gain = 20 x (0.5 + intellect/100) x (1 - skill/cap)")
	check(close(CombatRules.course_gain(50.0, 15.0, 30.0), 10.0), "course gain halves at half the cap")
	check(close(CombatRules.course_gain(50.0, 0.0, 0.0), 0.0), "no cap gives no gain")
	check(close(CombatRules.course_gain(100.0, 0.0, 30.0), 30.0), "intellect 100 gives 30 gain at cap 30")
	free_world(world)


# ------------------------------------------------------------------ 2. carried items -> role and values

func test_roles_and_gear() -> void:
	var world := make_world(3)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var combat: CombatManager = world["combat"]
	check(bool(military.mobilize_militia(1)["ok"]), "person 1 mobilized for the gear test")
	var gear := combat.gear_for(1)
	check(gear["weapon_id"] == &"fists" and gear["role"] == CombatRules.ROLE_MILITIA and gear["protection"] == 0.0, "empty hands: fists, Militia, no protection")
	check(gear["has_shield"] == false and gear["has_body_armour"] == false and gear["equipped_count"] == 0, "empty loadout reports no shield or armour")

	check(give_tool(world, 1, &"tool_hoe"), "hoe assigned to person 1")
	gear = combat.gear_for(1)
	check(gear["weapon_id"] == &"work_tool" and gear["role"] == CombatRules.ROLE_MILITIA, "work tool in hand -> Militia")
	check(close(float(combat._weapon_of(gear).damage), 10.0) and close(float(combat._weapon_of(gear).reach), 1.3), "work tool uses the 10 damage / 1.3 m row")
	check(combat.role_of(1) == CombatRules.ROLE_MILITIA, "role_of reads the carried tool")

	check(give_equipment(world, 1, &"weapon_bow") > 0, "bow equipped in the main hand")
	gear = combat.gear_for(1)
	check(gear["weapon_id"] == &"bow" and gear["role"] == CombatRules.ROLE_ARCHER, "bow changes the role to Archer")
	check(combat._weapon_of(gear).ranged and combat._weapon_of(gear).ammo == 20 and close(float(combat._weapon_of(gear).damage), 14.0), "bow carries 20 arrows and 14 damage")
	check(combat.role_of(1) == CombatRules.ROLE_ARCHER, "role_of follows the bow")

	check(unequip(world, 1, &"MAIN_HAND"), "bow unequipped")
	check(give_equipment(world, 1, &"weapon_spear") > 0, "spear equipped")
	gear = combat.gear_for(1)
	check(gear["weapon_id"] == &"spear" and gear["role"] == CombatRules.ROLE_SPEARMAN, "spear changes the role to Spearman")
	check(close(float(combat._weapon_of(gear).reach), 2.2) and close(float(combat._weapon_of(gear).damage), 16.0), "spear uses the 16 damage / 2.2 m row")

	check(unequip(world, 1, &"MAIN_HAND") and give_equipment(world, 1, &"weapon_sword") > 0, "sword equipped")
	check(combat.role_of(1) == CombatRules.ROLE_ASSAULT_FIGHTER, "sword without a shield -> Assault fighter")
	check(give_equipment(world, 1, &"shield_wooden") > 0, "wooden shield equipped")
	gear = combat.gear_for(1)
	check(gear["role"] == CombatRules.ROLE_SHIELD_FIGHTER and gear["has_shield"] and close(float(gear["block"]), 0.25), "sword + shield -> Shield fighter with 25% block")
	check(close(float(gear["speed_penalty"]), 0.03), "round shield costs 3% speed")

	check(unequip(world, 1, &"OFF_HAND"), "shield unequipped")
	check(combat.role_of(1) == CombatRules.ROLE_ASSAULT_FIGHTER and combat.gear_for(1)["has_shield"] == false, "removing the shield changes the role back to Assault fighter")

	check(give_equipment(world, 1, &"armor_gambeson") > 0, "gambeson equipped")
	gear = combat.gear_for(1)
	check(close(float(gear["protection"]), 0.15) and gear["has_body_armour"] and close(float(gear["speed_penalty"]), 0.02), "gambeson: 15% protection, 2% penalty")
	check(give_equipment(world, 1, &"helmet_iron") > 0, "iron helmet equipped")
	gear = combat.gear_for(1)
	check(close(float(gear["protection"]), 0.23) and gear["has_helmet"] and close(float(gear["speed_penalty"]), 0.03), "helmet adds 8% protection and 1% penalty")
	check(int(gear["equipped_count"]) == 3, "three carried pieces are counted (sword, gambeson, helmet)")

	check(unequip(world, 1, &"BODY") and give_equipment(world, 1, &"armor_mail") > 0, "chainmail equipped")
	gear = combat.gear_for(1)
	check(close(float(gear["protection"]), 0.48) and close(float(gear["speed_penalty"]), 0.11), "chainmail + helmet: 48% protection, 11% penalty")
	check(military.equipment.invariant_violations().is_empty(), "equipment invariants hold after gear changes")
	free_world(world)


# ------------------------------------------------------------------ 3. call to arms eligibility (§5.1)

func test_call_to_arms_eligibility() -> void:
	var world := make_world(2)
	var society: PopulationManager = world["society"]
	var behaviour: BehaviourManager = world["behaviour"]
	var military: MilitaryManager = world["military"]
	var combat: CombatManager = world["combat"]
	var p1: PersonData = society.persons[1]
	p1.age = 25
	p1.health = 100.0
	var p2: PersonData = society.persons[2]
	p2.age = 17
	p2.health = 100.0
	var p3: PersonData = society.persons[3]
	p3.age = 12
	p3.health = 100.0
	var p4: PersonData = society.persons[4]
	p4.age = 30
	p4.health = 100.0
	p4.pregnant = true
	var p5: PersonData = society.persons[5]
	p5.age = 40
	p5.health = 30.0
	var p6: PersonData = society.persons[6]
	p6.age = 60
	p6.health = 100.0
	var p7: PersonData = society.persons[7]
	p7.age = 55
	p7.health = 100.0
	var p8: PersonData = society.persons[8]
	p8.age = 54
	p8.health = 40.0
	check(not combat.can_fight(p2) and not combat.can_fight(p3) and not combat.can_fight(p4) and not combat.can_fight(p5), "youth, child, pregnant and low-health adults cannot fight")
	check(combat.can_fight(p1) and combat.can_fight(p8) and not combat.can_fight(p6) and not combat.can_fight(p7), "adults 18-54 with health >= 40 fight; 55+ defend only near home")
	var result := combat.call_to_arms()
	check(bool(result["ok"]) and int(result["called"]) == 2, "call to arms mobilises the two eligible fighters")
	check(result["fighters"] == [1, 8], "fighters are the 25-year-old and the 54-year-old at health 40")
	check(result["home_defence"] == [6, 7], "adults 55+ are assigned to defend near home")
	var sheltered: Dictionary = result["sheltered"]
	check(str(sheltered.get(2, "")) == "child" and str(sheltered.get(3, "")) == "child", "child and youth are sheltered")
	check(str(sheltered.get(4, "")) == "pregnant", "pregnant woman is sheltered")
	check(str(sheltered.get(5, "")) == "health", "adult with health below 40 is sheltered")
	for pid in [2, 3, 4, 5]:
		var person: PersonData = society.persons[pid]
		check(not combat.mobilised.has(pid) and military.active_profile(pid) == null
			and person.mode != BehaviourRules.MODE_COMMAND and person.command.is_empty(),
			"person %d is not mobilised, has no service profile and no command" % pid)
	check(combat.mobilised.has(1) and military.is_militia_active(1), "fighter 1 is an active militia member")
	check(military.is_militia_active(8) and combat.mobilised.has(8), "fighter 8 (54, health 40) is an active militia member")
	check(p1.mode == BehaviourRules.MODE_COMMAND and str(p1.command.get("type", "")) == "to_arms", "fighter 1 is in Command mode with a to-arms order")
	check(p1.command.get("home_defence", false) == false, "fighter 1 rallies to the field")
	check(bool(combat.mobilised[6]["home_defence"]) and military.active_profile(6) == null, "elder 6 defends home without a militia profile")
	check(p6.mode == BehaviourRules.MODE_COMMAND, "elder 6 is in Command mode while defending home")
	var act6 := behaviour.decide(p6, 40.0)
	check(act6.state == &"WAITING" and act6.reason == "To arms: defending near home", "elder 6 holds near home with a readable reason")
	var act1 := behaviour.decide(p1, 40.0)
	check(act1.state == &"PREPARING_FOR_WORK" and act1.target == &"rally_point" and act1.reason.find("rallying at the rally point") >= 0, "fighter 1 rallies at the rally point with a readable reason")
	check(p1.activity_layer == &"COMMAND", "to-arms activity comes from the Command layer")

	# Work share: a fighter loses work time; a sheltered worker keeps working.
	society.assign_job(1, &"farmer")
	society.assign_job(5, &"farmer")
	give_tool(world, 5, &"tool_hoe")
	var t := 20.0
	while t < 40.0:
		society.set_schedule_time(t)
		behaviour.advance(0.5, t)
		t += 0.5
	check(p1.lost_work_seconds > 0.0 and behaviour.work_share(p1) < 1.0, "a fighter answering the call loses work share")
	check(close(p5.lost_work_seconds, 0.0) and close(behaviour.work_share(p5), 1.0), "a sheltered worker keeps the full work share")
	check(combat.stand_down_arms()["stood_down"] == 4, "stand down releases the two fighters and the two home defenders")

	# Optional policy: keep one parent of young children at home.
	var world2 := make_world(2)
	var society2: PopulationManager = world2["society"]
	var combat2: CombatManager = world2["combat"]
	combat2.policy = combat2.policy.duplicate(true)
	combat2.policy.keep_one_parent_home = true
	var child := PersonData.new()
	child.id = 9
	child.name = "Child"
	child.age = 6
	child.household_id = 1
	child.family_id = 1
	child.father_id = 1
	child.mother_id = 2
	society2.persons[9] = child
	(society2.households[1] as HouseholdData).member_ids.append(9)
	for pid in [3, 4, 5, 6, 7, 8]:
		society2.persons[pid].age = 10
	var result2 := combat2.call_to_arms()
	check(result2["fighters"] == [1], "keep-one-parent-home policy: one parent answers")
	check(str((result2["sheltered"] as Dictionary).get(2, "")) == "parent_home", "the other parent of a young child stays home")
	free_world(world)
	free_world(world2)


# ------------------------------------------------------------------ 4. ten call / stand-down cycles, no duplicates

func test_call_and_stand_down_ten_cycles() -> void:
	var world := make_world(4)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var combat: CombatManager = world["combat"]
	for pid in society.persons:
		society.assign_job(int(pid), &"farmer")
	var jobs_before: Dictionary = {}
	for pid in society.persons:
		jobs_before[int(pid)] = society.persons[pid].job_id
	var instances_before := military.equipment.instances.size()
	var store_ids: Array[int] = []
	for def_id in [&"weapon_spear", &"shield_wooden", &"armor_gambeson", &"helmet_iron"]:
		var instance_id := military.equipment.add_instance(def_id, "government", 0)
		store_ids.append(instance_id)
	check(military.equipment.instances.size() == instances_before + 4, "four government armoury items added")
	var all_ok := true
	var armed_each := true
	var returned_each := true
	for cycle in 10:
		var result := combat.call_to_arms()
		if int(result["called"]) != 8 or int(result["armed"]) != 1:
			all_ok = false
		if int(result["armed"]) != 1:
			armed_each = false
		var stand := combat.stand_down_arms()
		if int(stand["stood_down"]) != 8 or int(stand["gear_returned"]) != 4:
			returned_each = false
		if not combat.mobilised.is_empty() or military.active_count() != 0:
			all_ok = false
		if society.persons.size() != 8 or military.equipment.instances.size() != instances_before + 4:
			all_ok = false
		for instance_id in store_ids:
			var inst: EquipmentInstance = military.equipment.get_instance(instance_id)
			if inst.item_status != EquipmentInstance.IN_STORAGE or inst.custodian_person_id != -1:
				all_ok = false
		for pid in society.persons:
			var person: PersonData = society.persons[pid]
			if person.job_id != jobs_before[int(pid)] or person.mode == BehaviourRules.MODE_COMMAND or not person.command.is_empty():
				all_ok = false
		if not military.equipment.invariant_violations().is_empty():
			all_ok = false
		for pid in society.persons:
			var loadout := military.equipment.get_loadout(int(pid))
			if loadout != null and not loadout.assigned_instances.is_empty():
				all_ok = false
	check(all_ok, "ten call-to-arms / stand-down cycles keep eight people, four items, jobs and modes intact")
	check(armed_each, "the unarmed fighter fetches the same armoury gear every cycle")
	check(returned_each, "all four government items return to the armoury every stand down")
	check(military.profiles.size() == 80 and military.active_count() == 0, "each call archives one militia profile per fighter (80 total), none active")
	var person_ids_unique := true
	for profile in military.profiles.values():
		if not society.persons.has(profile.person_id):
			person_ids_unique = false
	check(person_ids_unique, "every service profile references an existing person (no duplicated people)")
	var active_persons: Dictionary = {}
	for pid in military.active_by_person:
		active_persons[int(pid)] = int(military.active_by_person[pid])
	check(active_persons.is_empty(), "no active service mapping remains after stand down")
	check(combat.mobilised_fighters().is_empty() and combat.mobilised_home_defenders().is_empty(), "no one stays mobilised")
	free_world(world)


# ------------------------------------------------------------------ 5. mustering, gear fetch and activities

func test_muster_and_activities() -> void:
	var world := make_world(5)
	var society: PopulationManager = world["society"]
	var behaviour: BehaviourManager = world["behaviour"]
	var military: MilitaryManager = world["military"]
	var combat: CombatManager = world["combat"]
	military.equipment.add_instance(&"weapon_spear", "government", 0)
	military.equipment.add_instance(&"shield_wooden", "government", 0)
	military.equipment.add_instance(&"armor_gambeson", "government", 0)
	military.equipment.add_instance(&"helmet_iron", "government", 0)
	var result := combat.call_to_arms()
	check(int(result["armed"]) == 1, "one unarmed fighter fetches armoury gear")
	check(str(combat.mobilised[1]["phase"]) == "muster" and close(float(combat.mobilised[1]["muster_remaining"]), 8.0), "four fetched pieces take 2 + 4 x 1.5 = 8 s (capped)")
	check(str(combat.mobilised[2]["phase"]) == "rally" and close(float(combat.mobilised[2]["muster_remaining"]), 0.0), "a fighter with nothing to fetch rallies at once")
	check(str(combat.mobilised[1]["role"]) == "spearman" and str(combat.mobilised[2]["role"]) == "militia", "roles follow the fetched gear")
	var act1 := behaviour.decide(society.persons[1], 40.0)
	check(act1.state == &"PREPARING_FOR_WORK" and act1.reason.find("fetching gear") >= 0 and act1.target == &"armoury", "muster activity explains the armoury fetch")
	var act2 := behaviour.decide(society.persons[2], 40.0)
	check(act2.state == &"PREPARING_FOR_WORK" and act2.reason.find("rallying at the rally point (Militia)") >= 0, "rally activity names the role")
	combat.advance(4.0)
	check(str(combat.mobilised[1]["phase"]) == "muster" and close(float(combat.mobilised[1]["muster_remaining"]), 4.0), "muster time passes with simulation time")
	combat.advance(4.0)
	check(str(combat.mobilised[1]["phase"]) == "rally" and str(society.persons[1].command.get("phase", "")) == "rally", "after 8 s the fighter is ready at the rally point")
	var act1b := behaviour.decide(society.persons[1], 40.0)
	check(act1b.reason.find("rallying at the rally point (Spearman)") >= 0, "rally reason names the Spearman role")
	var enc_result := combat.start_encounter("wolves", [{"kind": "wolf", "count": 1}])
	check(bool(enc_result["ok"]) and int(enc_result.get("encounter_id", -1)) >= 1, "encounter starts with the mobilised militia")
	var enc: Dictionary = combat.active_encounter()
	check(enc["defenders"].size() == 8 and enc["enemies"].size() == 1, "all eight fighters and one wolf are in the encounter")
	var entry: Dictionary = enc["defenders"][1]
	check(entry["gear"]["weapon_id"] == &"spear" and entry["gear"]["role"] == &"spearman", "encounter entry uses the fetched spear")
	check(close(float(entry["gear"]["protection"]), 0.23) and close(float(entry["gear"]["block"]), 0.25) and close(float(entry["gear"]["speed_penalty"]), 0.06), "gambeson + helmet + shield give 23% protection, 25% block, 6% penalty")
	check(int(entry["ammo"]) == 0 and str(combat.mobilised[1]["phase"]) == "fight", "melee fighter enters the fight with no ammunition")
	var act1c := behaviour.decide(society.persons[1], 40.0)
	check(act1c.state == &"FIGHTING" and act1c.reason == "Fighting: Spearman", "fighting activity names the role")
	var fighter: PersonData = society.persons[1]
	var expected_morale: float = 40.0 + 0.3 * fighter.spirit + 0.2 * combat._discipline(fighter) + 15.0
	check(close(float(entry["morale"]), minf(100.0, expected_morale)), "morale starts at 40 + 0.3 spirit + 0.2 discipline + 15 defending home")
	combat.end_encounter()
	combat.stand_down_arms()
	free_world(world)


# ------------------------------------------------------------------ 6. encounter combat

func test_encounter_combat() -> void:
	var world := make_world(6)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var combat: CombatManager = world["combat"]
	check(bool(military.mobilize_militia(1)["ok"]), "person 1 mobilized for the fight")
	give_equipment(world, 1, &"weapon_sword")
	give_equipment(world, 1, &"shield_wooden")
	give_equipment(world, 1, &"armor_gambeson")
	give_equipment(world, 1, &"helmet_iron")
	society.persons[1].combat_skills[&"melee"] = 60.0
	set_attrs(society.persons[1], {"strength": 80})
	check(bool(military.mobilize_militia(2)["ok"]), "person 2 mobilized for the fight")
	give_equipment(world, 2, &"weapon_spear")
	give_equipment(world, 2, &"armor_gambeson")
	society.persons[2].combat_skills[&"melee"] = 40.0
	set_attrs(society.persons[2], {"strength": 70})
	check(bool(military.mobilize_militia(3)["ok"]), "person 3 mobilized as archer")
	give_equipment(world, 3, &"weapon_bow")
	society.persons[3].combat_skills[&"archery"] = 50.0
	check(combat.role_of(3) == CombatRules.ROLE_ARCHER, "archer role from the bow")
	make_children_except(society, [1, 2, 3])
	var call := combat.call_to_arms()
	check(call["fighters"] == [1, 2, 3], "the three armed militia answer the call")
	var start := combat.start_encounter("wolves", [{"kind": "wolf", "count": 1}])
	check(bool(start["ok"]), "encounter against a wolf starts")
	var enc: Dictionary = combat.active_encounter()
	check(enc["defenders"].size() == 3 and enc["enemies"].size() == 1, "three armed defenders face one wolf")
	var archer_entry: Dictionary = enc["defenders"][3]
	check(int(archer_entry["ammo"]) == 20, "archer enters with 20 arrows")
	combat.advance(0.25)
	var after_one: Dictionary = combat.active_encounter()
	check(int(archer_entry["attacks"]) >= 1, "the archer shoots from range on the first tick")
	check(int(archer_entry["ammo"]) == 19, "one arrow is used per shot")
	var remaining := run_until_resolved(combat, 120.0)
	check(remaining.is_empty() and combat.active_encounter_id == -1, "the fight resolves and ends")
	var record: Dictionary = combat.records[combat.records.size() - 1]
	check(str(record["outcome"]) == "victory", "the militia wins against one wolf")
	check(int(record["defenders"]) == 3 and int(record["enemies"]) == 1, "fight record stores both sides")
	check(int(record["dead"]) == 0 and int(record["fallen"]) == 0, "nobody falls against a single wolf")
	var enc_after: Dictionary = last_encounter(combat)
	check(bool(enc_after["resolved"]) and not bool(enc_after["active"]), "encounter marked resolved and inactive")
	var enemy_down := false
	for eid in enc_after["enemies"]:
		if bool(enc_after["enemies"][eid]["down"]):
			enemy_down = true
	check(enemy_down, "the wolf is down")
	var total_attacks := 0
	var total_damage := 0.0
	for pid in enc_after["defenders"]:
		total_attacks += int(enc_after["defenders"][pid]["attacks"])
		total_damage += float(enc_after["defenders"][pid]["damage_dealt"])
	check(total_attacks > 0 and total_damage > 0.0, "defenders attacked and dealt damage")
	var wolf_slayer := false
	for person in society.persons.values():
		if person.titles.has("Wolfslayer"):
			wolf_slayer = true
	check(wolf_slayer, "felling a wolf earns the name Wolfslayer")
	var battle_chronicle := false
	for entry in society.village_chronicle:
		if str(entry.get("type", "")) == "battle":
			battle_chronicle = true
	check(battle_chronicle, "the fight is recorded in the village chronicle")
	check(str(combat.mobilised[1]["phase"]) == "rally" and str(society.persons[1].command.get("phase", "")) == "rally", "after the fight the militia returns to the rally state until stand down")
	check(combat.records.size() == 1, "one fight record appended")
	# A professional soldier is always ready without a call to arms.
	var world2 := make_world(6)
	var society2: PopulationManager = world2["society"]
	var military2: MilitaryManager = world2["military"]
	var combat2: CombatManager = world2["combat"]
	check(bool(military2.recruit_professional(1)["ok"]), "person 1 recruited as professional soldier")
	give_equipment(world2, 1, &"weapon_sword")
	var start2 := combat2.start_encounter("bandits", [{"kind": "bandit", "count": 1}])
	check(bool(start2["ok"]) and (combat2.active_encounter()["defenders"] as Dictionary).has(1), "professional soldiers defend without a call to arms")
	combat2.end_encounter()
	free_world(world)
	free_world(world2)


# ------------------------------------------------------------------ 7. morale, fleeing and rallying (§5.6)

func test_morale_flee_rally() -> void:
	var world := make_world(7)
	var society: PopulationManager = world["society"]
	var combat: CombatManager = world["combat"]
	make_children_except(society, [1])
	var person: PersonData = society.persons[1]
	person.age = 25
	person.health = 100.0
	var call := combat.call_to_arms()
	check(call["fighters"] == [1], "only the adult answers")
	combat.start_encounter("bandits", [{"kind": "bandit", "count": 2}])
	var enc: Dictionary = combat.active_encounter()
	var entry: Dictionary = enc["defenders"][1]
	var start_morale := 40.0 + 0.3 * person.spirit + 0.2 * combat._discipline(person) + 15.0
	check(close(float(entry["morale"]), minf(100.0, start_morale)), "defending home adds +15 morale")
	person.health = 30.0
	combat.advance(0.25)
	check(bool(entry["flags"].get("outnumbered", false)), "outnumbered two to one is flagged")
	check(bool(entry["flags"].get("low_health", false)), "own health below 40 is flagged")
	check(close(float(entry["morale"]), start_morale - 15.0 - 10.0), "outnumbered -15 and low health -10 applied once")
	var morale_after_first := float(entry["morale"])
	combat.advance(0.25)
	check(close(float(entry["morale"]), morale_after_first), "morale events are not applied twice")
	combat.end_encounter()
	free_world(world)

	# Flee below 25 and rally after 10 s near a leader.
	var world2 := make_world(8)
	var society2: PopulationManager = world2["society"]
	var combat2: CombatManager = world2["combat"]
	make_children_except(society2, [1, 2])
	society2.persons[1].age = 25
	society2.persons[2].age = 25
	society2.persons[2].health = 100.0
	combat2.call_to_arms()
	combat2.start_encounter("wolves", [{"kind": "wolf", "count": 1}])
	var enc2: Dictionary = combat2.active_encounter()
	for eid in enc2["enemies"]:
		enc2["enemies"][eid]["health"] = 1000.0
		enc2["enemies"][eid]["damage"] = 2.0
	var a: Dictionary = enc2["defenders"][1]
	var b: Dictionary = enc2["defenders"][2]
	a["leader_id"] = 2
	b["leader_id"] = 2
	b["pos"] = Vector2(0.0, 0.0)
	a["pos"] = Vector2(-1.0, 0.0)
	combat2.issue_order(2, &"hold")
	combat2.set_stance(2, &"hold_ground")
	a["morale"] = 10.0
	combat2.advance(0.25)
	check(bool(a["fled"]), "morale below 25 makes the defender flee to shelter (10 + 10 leader - below 25)")
	check(not bool(b["fled"]), "the steady leader keeps fighting")
	var rallied := false
	for i in 48:
		combat2.advance(0.25)
		if not bool(a["fled"]):
			rallied = true
			break
	check(rallied, "a fled defender rallies after 10 s near the leader")
	check(float(a["morale"]) >= 25.0 and bool(a["flags"].get("leader_near", false)), "rally restores morale to the threshold and records the leader bonus")
	combat2.end_encounter()
	free_world(world2)


# ------------------------------------------------------------------ 8. falling, wounds, death, scars (§5.7)

func weak_world(seed_value: int) -> Dictionary:
	var world := make_world(seed_value, "SPRING", false)
	var society: PopulationManager = world["society"]
	var combat: CombatManager = world["combat"]
	make_children_except(society, [1])
	var person: PersonData = society.persons[1]
	person.age = 25
	person.health = 100.0
	person.spirit = 70.0
	person.attributes["strength"] = 10
	person.attributes["speed"] = 10
	person.attributes["resilience"] = 40
	combat.policy = combat.policy.duplicate(true)
	combat.call_to_arms()
	combat.start_encounter("bandits", [{"kind": "bandit", "count": 1}])
	var enc: Dictionary = combat.active_encounter()
	for eid in enc["enemies"]:
		var enemy: Dictionary = enc["enemies"][eid]
		enemy["damage"] = 200.0
		enemy["skill"] = 100.0
		enemy["speed"] = 12.0
		enemy["attack_seconds"] = 0.25
		enemy["health"] = 1000.0
		enemy["morale"] = 100.0
	return world


func test_down_wounds_death_scar() -> void:
	# Death branch: forced 100% death chance after the fight.
	var world := weak_world(21)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var combat: CombatManager = world["combat"]
	combat.policy.death_chance_base = 1.0
	combat.policy.death_chance_healer = 0.0
	combat.policy.death_chance_armour = 0.0
	combat.policy.death_chance_min = 1.0
	run_until_resolved(combat, 60.0)
	var dead_person: PersonData = society.persons[1]
	check(not dead_person.alive, "a downed defender can die of wounds after the fight")
	check(not combat.mobilised.has(1), "the dead fighter leaves the militia list")
	check(military.active_profile(1) == null, "death closes the service profile")
	check(combat.records[combat.records.size() - 1]["dead"] == 1, "fight record counts the dead")
	check(combat.records[combat.records.size() - 1]["wounded"] == 0, "fight record counts no wounded when the defender dies")
	check(society.persons.size() == 8, "the dead person keeps their identity record")
	check(dead_person.job_id == &"", "death clears the job through the Society system")
	check(society.treasury.balance("treasury") >= 0, "death settlement runs through the Society system")
	free_world(world)

	# Survivor branch: 0% death chance, 100% scar chance.
	var world2 := weak_world(22)
	var society2: PopulationManager = world2["society"]
	var military2: MilitaryManager = world2["military"]
	var combat2: CombatManager = world2["combat"]
	combat2.policy.death_chance_base = 0.0
	combat2.policy.death_chance_healer = 0.0
	combat2.policy.death_chance_armour = 0.0
	combat2.policy.death_chance_min = 0.0
	combat2.policy.scar_chance = 1.0
	var person: PersonData = society2.persons[1]
	var strength_before := int(person.attr("strength"))
	var speed_before := int(person.attr("speed"))
	var resilience_before := int(person.attr("resilience"))
	var discipline_before := float(military2.active_profile(1).military_attr("discipline"))
	run_until_resolved(combat2, 60.0)
	check(person.alive and person.wounded, "a downed defender can survive, wounded")
	check(close(person.health, 10.0), "a wounded survivor returns with 10 health")
	check(person.scars == 1, "a survivor keeps a scar")
	var lost := (strength_before - int(person.attr("strength"))) + (speed_before - int(person.attr("speed"))) + (resilience_before - int(person.attr("resilience")))
	check(lost == 5, "a scar costs 5 points of one physical attribute")
	check(close(float(military2.active_profile(1).military_attr("discipline")), discipline_before + 5.0), "a scar gives +5 discipline on the service profile")
	check(close(float(person.combat_skills.get(CombatRules.SKILL_DISCIPLINE, 0.0)), 5.0), "a scar also adds +5 discipline to the combat record")
	var record: Dictionary = combat2.records[combat2.records.size() - 1]
	check(int(record["fallen"]) == 1 and int(record["wounded"]) == 1 and int(record["dead"]) == 0 and int(record["scars"]) == 1, "fight record counts fallen, wounded and scars")
	check(not combat2.can_fight(person), "a wounded person cannot be called to arms again")
	society2.process_season("SPRING", 1)
	check(person.health >= 55.0 and person.health < 65.0 and person.wounded, "a wounded survivor recovers about 45 health in the first season")
	society2.process_season("SUMMER", 1)
	check(close(person.health, 100.0) and not person.wounded, "a wounded survivor is fully recovered after two seasons")
	check(combat2.can_fight(person), "a recovered person can answer the call again")
	free_world(world2)


# ------------------------------------------------------------------ 9. squads, orders, stances, formations (§5.8)

func test_squads_orders_stances_formations() -> void:
	var world := make_world(9)
	var society: PopulationManager = world["society"]
	var combat: CombatManager = world["combat"]
	for pid in society.persons:
		set_attrs(society.persons[pid], {"speed": 50})
	society.persons[3].combat_skills[&"leadership"] = 80.0
	check(str(combat.create_squad([1, 2, 3])["reason"]) == "size", "a squad needs 4-12 people")
	var squad_a := combat.create_squad([1, 2, 3, 4])
	check(bool(squad_a["ok"]) and int(squad_a["leader_id"]) == 3, "the best leader commands the squad")
	check(str(combat.create_squad([2, 3, 5, 6])["reason"]) == "already_in_squad", "a person serves in one squad at a time")
	var squad_b := combat.create_squad([5, 6, 7, 8])
	check(bool(squad_b["ok"]) and int(squad_b["leader_id"]) == 5, "second squad created")
	combat.call_to_arms()
	combat.start_encounter("bandits", [{"kind": "bandit", "count": 2}])
	var enc: Dictionary = combat.active_encounter()
	check(int(enc["defenders"][1]["leader_id"]) == 3 and int(enc["defenders"][4]["leader_id"]) == 3, "squad members follow their leader")
	var squad_a_id := int(squad_a["squad_id"])
	var squad_b_id := int(squad_b["squad_id"])
	check(combat.set_squad_formation(squad_a_id, &"shield_wall"), "squad formation set to shield wall")
	check(str(enc["defenders"][1]["formation"]) == "shield_wall", "formation reaches the encounter entries")
	check(not combat.set_squad_formation(squad_a_id, &"wedge"), "unknown formation refused")

	# Speed: line moves at full speed, shield wall at 60%.
	var x_a_before: float = (enc["defenders"][1]["pos"] as Vector2).x
	var x_b_before: float = (enc["defenders"][5]["pos"] as Vector2).x
	combat.advance(0.25)
	var wall_step := (enc["defenders"][1]["pos"] as Vector2).x - x_a_before
	var line_step := (enc["defenders"][5]["pos"] as Vector2).x - x_b_before
	check(close(line_step, 1.7 * 0.25, 0.005), "line squad advances at 1.7 m/s with Speed 50")
	check(close(wall_step, 1.02 * 0.25, 0.005), "shield wall advances at 60% speed")
	check(close(wall_step / line_step, 0.6, 0.01), "shield wall speed ratio is 0.6")

	check(combat.set_squad_stance(squad_a_id, &"hold_ground"), "squad stance set")
	check(combat.set_squad_order(squad_a_id, &"hold"), "squad order set")
	check(str(enc["defenders"][2]["order"]) == "hold" and str(enc["defenders"][2]["stance"]) == "hold_ground", "order and stance reach every squad member")
	check(not combat.set_squad_stance(squad_a_id, &"berserk"), "unknown stance refused")
	check(not combat.set_squad_order(squad_a_id, &"charge"), "unknown order refused")

	# Orders and stances.
	combat.set_squad_order(squad_b_id, &"hold")
	var pos_hold: Vector2 = enc["defenders"][6]["pos"]
	combat.advance(0.25)
	check((enc["defenders"][6]["pos"] as Vector2).distance_to(pos_hold) < 0.001, "hold order keeps the defender in place")
	check(combat.issue_order(6, &"retreat"), "retreat order accepted")
	var x_before: float = (enc["defenders"][6]["pos"] as Vector2).x
	combat.advance(0.25)
	check((enc["defenders"][6]["pos"] as Vector2).x < x_before - 0.01, "retreat moves the defender away from the enemy")
	check(combat.issue_order(6, &"guard"), "guard order accepted")
	var pos_guard: Vector2 = enc["defenders"][6]["pos"]
	combat.advance(0.25)
	check((enc["defenders"][6]["pos"] as Vector2).distance_to(pos_guard) < 0.001, "guard order holds the place")
	check(combat.issue_order(6, &"follow"), "follow order accepted")
	var leader_pos: Vector2 = enc["defenders"][5]["pos"]
	enc["defenders"][6]["pos"] = leader_pos + Vector2(4.0, 0.0)
	var follow_before: float = (enc["defenders"][6]["pos"] as Vector2).distance_to(leader_pos)
	combat.advance(0.25)
	check((enc["defenders"][6]["pos"] as Vector2).distance_to(leader_pos) < follow_before - 0.01, "follow moves toward the squad leader")
	check(combat.issue_order(6, &"attack") and combat.set_stance(6, &"hold_ground"), "attack order with hold-ground stance")
	var pos_stance: Vector2 = enc["defenders"][6]["pos"]
	combat.advance(0.25)
	check((enc["defenders"][6]["pos"] as Vector2).distance_to(pos_stance) < 0.001, "hold-ground stance does not advance")
	check(combat.set_stance(6, &"avoid"), "avoid stance set")
	var enemy_pos: Vector2 = (enc["enemies"][10001] as Dictionary)["pos"]
	enc["defenders"][6]["pos"] = enemy_pos + Vector2(-3.0, 0.0)
	var avoid_before: float = (enc["defenders"][6]["pos"] as Vector2).distance_to(enemy_pos)
	combat.advance(0.25)
	check((enc["defenders"][6]["pos"] as Vector2).distance_to(enemy_pos) > avoid_before + 0.01, "avoid stance backs away from a nearby enemy")
	check(not combat.issue_order(6, &"dance"), "unknown order refused")
	check(not combat.issue_order(99, &"hold"), "order for a person outside the fight refused")
	check(not combat.set_stance(6, &"cower"), "unknown stance refused")
	check(combat.issue_order(4, &"stand_down"), "stand-down order accepted")
	check(not combat.mobilised.has(4) and bool(enc["defenders"][4]["left"]), "stand-down order removes only that person from the fight")
	check(str(society.persons[4].mode) != "COMMAND", "stand-down order restores the previous mode")
	combat.end_encounter()
	free_world(world)


# ------------------------------------------------------------------ 10. training: building and enrolment (§6)

func test_training_building_and_courses() -> void:
	var world := make_world(10)
	var society: PopulationManager = world["society"]
	var training: TrainingManager = world["training"]
	check(training.guard_level == 1 and training.places() == 2 and training.skill_cap() == 30.0 and training.cost_per_trainee() == 1000, "L1 watch platform: 2 places, cap 30, 10 coins per trainee")
	check(training.building().display_name == "Watch platform", "L1 building name")
	check(training.set_guard_level(2) and training.places() == 4 and training.skill_cap() == 60.0 and training.cost_per_trainee() == 2000, "L2 watchtower: 4 places, cap 60, 20 coins")
	check(training.set_guard_level(3) and training.places() == 8 and training.skill_cap() == 90.0 and training.cost_per_trainee() == 3000, "L3 keep: 8 places, cap 90, 30 coins")
	check(not training.set_guard_level(4) and training.guard_level == 3, "unknown guard level refused")
	training.set_guard_level(1)
	check(training.courses.size() == 7 and training.course(&"melee").skill_id == &"melee"
		and training.course(&"archery").skill_id == &"archery" and training.course(&"defence").skill_id == &"defence"
		and training.course(&"conditioning").skill_id == &"conditioning" and training.course(&"discipline").skill_id == &"discipline"
		and training.course(&"leadership").skill_id == &"leadership" and training.course(&"field_care").skill_id == &"field_care",
		"seven courses: Melee, Archery, Defence, Conditioning, Discipline, Leadership, Field care")
	check(Array(training.course(&"conditioning").choice_attributes) == ["strength", "speed"], "Conditioning raises the better of strength or speed")
	society.persons[2].age = 10
	check(str(training.can_enroll(2, &"melee")["reason"]) == "too_young", "children and youths receive no military training")
	check(not bool(training.enroll(2, &"melee")["ok"]), "enrolment of a child refused")
	check(str(training.can_enroll(1, &"archery_bad")["reason"]) == "unknown_course", "unknown course refused")
	var treasury_before := society.treasury.balance("treasury")
	var trader_before := society.treasury.balance("trader")
	var first := training.enroll(1, &"melee")
	check(bool(first["ok"]) and int(first["cost"]) == 1000, "enrolment costs 10 coins at L1")
	check(society.treasury.balance("treasury") == treasury_before - 1000 and society.treasury.balance("trader") == trader_before + 1000, "cost paid from the treasury to the trader")
	var entry: Dictionary = society.treasury.ledger[society.treasury.ledger.size() - 1]
	check(str(entry["reason"]) == "guard_training" and int(entry["amount"]) == 1000, "training cost recorded in the ledger")
	check(training.enrolled(1) and training.course_of(1).id == &"melee" and training.enrollment_count() == 1, "enrolment recorded")
	check(str(training.can_enroll(1, &"archery")["reason"]) == "already_enrolled", "one course per trainee per season")
	check(bool(training.enroll(3, &"melee")["ok"]) and training.enrollment_count() == 2, "second trainee fills the watch platform")
	check(str(training.can_enroll(5, &"melee")["reason"]) == "full", "a full guard building refuses more trainees")
	society.treasury.accounts["treasury"] = 500
	training.cancel(1)
	check(str(training.can_enroll(1, &"melee")["reason"]) == "insufficient_funds", "training refused without coins")
	society.treasury.accounts["treasury"] = treasury_before
	check(training.cancel(3) and training.enrollment_count() == 0, "enrolment can be cancelled")
	check(not training.cancel(3), "cancelling twice refused")
	free_world(world)


# ------------------------------------------------------------------ 11. training gains, cap, instructor

func test_training_gain_cap_instructor() -> void:
	var world := make_world(11)
	var society: PopulationManager = world["society"]
	var training: TrainingManager = world["training"]
	var p1: PersonData = society.persons[1]
	p1.age = 25
	set_attrs(p1, {"intellect": 50, "strength": 60, "speed": 40})
	check(bool(training.enroll(1, &"melee")["ok"]), "person 1 enrols in Melee at L1")
	var summary := society.process_season("SPRING", 1)
	check(close(training.skill(1, &"melee"), 20.0), "first season: 20 x (0.5 + 50/100) x (1 - 0/30) = 20")
	check(int(summary.get("guard_training", 0)) == 1, "summary counts one trained trainee")
	check(training.enrollment_count() == 0, "a course lasts one season; enrolment ends after settlement")
	var record: Dictionary = training.records[training.records.size() - 1]
	check(str(record["course_id"]) == "melee" and close(float(record["gain"]), 20.0) and str(record["blocked"]) == "", "training record stores course, gain and no block")
	check(bool(training.enroll(1, &"melee")["ok"]), "person 1 re-enrols for summer")
	society.process_season("SUMMER", 1)
	check(close(training.skill(1, &"melee"), 20.0 + 20.0 * (1.0 - 20.0 / 30.0)), "second season gain shrinks with (1 - skill/cap)")
	# Same-season settlement never applies the gain twice.
	society.process_season("SUMMER", 1)
	check(close(training.skill(1, &"melee"), 20.0 + 20.0 * (1.0 - 20.0 / 30.0)), "a repeated settlement for the same season adds nothing")
	# L1 cap: with an instructor the skill never passes 30.
	society.persons[2].combat_skills[&"melee"] = 95.0
	var max_seen := 0.0
	for i in 8:
		training.record_use(2, &"melee")
		training.enroll(1, &"melee")
		society.process_season(SEASONS[(i + 2) % 4], 1 + int((i + 2) / 4))
		max_seen = maxf(max_seen, training.skill(1, &"melee"))
	check(max_seen <= 30.0 + 0.0001 and max_seen > 28.0, "training at the watch platform never passes the cap of 30 (max %.3f)" % max_seen)
	# L3 cap 90: gains continue towards 90 but never pass it.
	training.set_guard_level(3)
	society.treasury.accounts["treasury"] = 1000000
	var start_index := 10
	for i in 10:
		training.record_use(2, &"melee")
		training.enroll(1, &"melee")
		society.process_season(SEASONS[(start_index + i) % 4], 1 + int((start_index + i) / 4))
	check(training.skill(1, &"melee") <= 90.0 + 0.0001, "training at the keep never passes the cap of 90")
	check(training.skill(1, &"melee") > 80.0, "ten seasons at the keep bring the skill above 80 (%.2f)" % training.skill(1, &"melee"))
	check(training.cost_per_trainee() == 3000, "keep training costs 30 coins per trainee")
	free_world(world)

	# Instructor rule: above skill 30 a higher-skilled instructor is needed.
	var world2 := make_world(12)
	var society2: PopulationManager = world2["society"]
	var training2: TrainingManager = world2["training"]
	var p3: PersonData = society2.persons[3]
	p3.age = 25
	set_attrs(p3, {"intellect": 50})
	p3.combat_skills[&"melee"] = 35.0
	p3.combat_skill_peaks[&"melee"] = 35.0
	training2.set_guard_level(2)
	society2.treasury.accounts["treasury"] = 1000000
	check(not training2.has_instructor(3, &"melee"), "no instructor above skill 35 exists")
	check(bool(training2.enroll(3, &"melee")["ok"]), "person 3 enrols in Melee at L2")
	var summary2 := society2.process_season("SPRING", 1)
	check(close(training2.skill(3, &"melee"), 35.0), "training above 30 without an instructor gives no gain")
	check(int(summary2.get("guard_training_blocked", 0)) == 1 and int(summary2.get("guard_training", 0)) == 0, "blocked training is reported in the summary")
	check(str(training2.records[training2.records.size() - 1]["blocked"]) == "no_instructor", "training record names the missing instructor")
	society2.persons[4].combat_skills[&"melee"] = 50.0
	check(training2.has_instructor(3, &"melee"), "a higher-skilled adult is an instructor")
	check(bool(training2.enroll(3, &"melee")["ok"]), "person 3 re-enrols with an instructor available")
	society2.process_season("SUMMER", 1)
	var expected := 35.0 + 20.0 * (0.5 + 50.0 / 100.0) * (1.0 - 35.0 / 60.0)
	check(close(training2.skill(3, &"melee"), expected, 0.01), "with an instructor the gain resumes: 35 + 20 x 1.0 x (1 - 35/60) = %.3f" % expected)
	# Conditioning raises the better of strength or speed by 1 and improves the Conditioning skill.
	var p5: PersonData = society2.persons[5]
	p5.age = 25
	set_attrs(p5, {"intellect": 50, "strength": 60, "speed": 40})
	check(bool(training2.enroll(5, &"conditioning")["ok"]), "person 5 enrols in Conditioning")
	society2.process_season("AUTUMN", 1)
	check(close(training2.skill(5, &"conditioning"), 20.0), "Conditioning skill improves by the course gain")
	check(int(p5.attr("strength")) == 61 and int(p5.attr("speed")) == 40, "Conditioning adds +1 to the better of strength or speed")
	check(close(training2.skill(5, &"melee"), 0.0), "other combat skills are unchanged by the course")
	# Training results stay on the person and mirror into an active service profile.
	check(bool(world2["military"].mobilize_militia(5)["ok"]), "person 5 joins the militia")
	check(close(float(world2["military"].active_profile(5).combat_skills.get(&"conditioning", 0.0)), 20.0), "a new service profile carries the trained combat skills")
	free_world(world2)


# ------------------------------------------------------------------ 12. work share, drill day

func test_training_work_share_and_drill() -> void:
	# Baseline world: no training.
	var world_a := make_world(13)
	var society_a: PopulationManager = world_a["society"]
	society_a.assign_job(1, &"woodcutter")
	society_a.persons[1].attributes["intellect"] = 50
	var summary_a := society_a.process_season("SPRING", 1)
	var wood_a := float(summary_a["production"].get("wood", 0.0))
	free_world(world_a)

	# Enrolled trainee keeps half work share.
	var world_b := make_world(13)
	var society_b: PopulationManager = world_b["society"]
	var training_b: TrainingManager = world_b["training"]
	society_b.assign_job(1, &"woodcutter")
	society_b.persons[1].attributes["intellect"] = 50
	check(bool(training_b.enroll(1, &"melee")["ok"]), "woodcutter enrols in Melee")
	check(close(training_b.work_factor(1), 0.5) and close(training_b.work_factor(2), 1.0), "trainee keeps half work share; others keep full share")
	var summary_b := society_b.process_season("SPRING", 1)
	var wood_b := float(summary_b["production"].get("wood", 0.0))
	check(wood_a > 0.0 and close(wood_b, wood_a * 0.5, 0.001), "a trainee's season output is half (%.3f vs %.3f)" % [wood_b, wood_a])
	check(training_b.enrollment_count() == 0 and close(training_b.skill(1, &"melee"), 20.0), "the course completes at season end")
	free_world(world_b)

	# Drill day policy: militia gain +3 skill and lose 0.2 work share.
	var world_c := make_world(14)
	var society_c: PopulationManager = world_c["society"]
	var military_c: MilitaryManager = world_c["military"]
	var training_c: TrainingManager = world_c["training"]
	check(bool(military_c.mobilize_militia(1)["ok"]) and bool(military_c.mobilize_militia(2)["ok"]), "two citizens mobilized for the drill day")
	training_c.drill_day = true
	check(close(training_c.work_factor(1), 0.8) and close(training_c.work_factor(3), 1.0), "drill day costs militia 0.2 work share only")
	var summary_c := society_c.process_season("SPRING", 1)
	check(close(training_c.skill(1, &"melee"), 3.0) and close(training_c.skill(2, &"melee"), 3.0), "drill day gives every militia +3 skill")
	check(close(training_c.skill(3, &"melee"), 0.0), "civilians gain nothing from the drill day")
	check(int(summary_c.get("drill_day_gain", 0)) == 2, "summary counts two militia drilled")
	check(close(military_c.work_factor(1), 0.5), "militia work factor still applies next to the drill")
	free_world(world_c)


# ------------------------------------------------------------------ 13. unused skill decay (§6)

func test_training_decay() -> void:
	var world := make_world(15)
	var society: PopulationManager = world["society"]
	var training: TrainingManager = world["training"]
	society.persons[1].combat_skills[&"melee"] = 20.0
	society.persons[1].combat_skill_peaks[&"melee"] = 20.0
	society.persons[2].combat_skills[&"melee"] = 20.0
	society.persons[2].combat_skill_peaks[&"melee"] = 20.0
	society.persons[3].combat_skills[&"melee"] = 20.0
	society.persons[3].combat_skill_peaks[&"melee"] = 20.0
	var four_seasons_ok := true
	for i in 4:
		training.record_use(2, &"melee")
		training.enroll(3, &"melee")
		society.process_season(SEASONS[i], 1)
		if not close(training.skill(1, &"melee"), 20.0):
			four_seasons_ok = false
	check(four_seasons_ok, "unused skill does not fade during the first 4 idle seasons")
	check(close(training.skill(2, &"melee"), 20.0), "a skill used in combat does not fade")
	check(training.skill(3, &"melee") > 20.0, "a trained skill keeps growing instead of fading")
	for i in 8:
		society.process_season(SEASONS[i % 4], 2 + int(i / 4))
	check(close(training.skill(1, &"melee"), 10.0), "after 4 idle seasons the skill drops 2 per season, never below half its peak (10)")
	check(int(society.persons[1].combat_skill_idle.get(&"melee", 0)) == 12, "idle seasons are counted per skill")
	free_world(world)


# ------------------------------------------------------------------ 14. save / load during a fight

func snapshot(world: Dictionary) -> Dictionary:
	var state := {
		"society": (world["society"] as PopulationManager).to_dict(),
		"military": (world["military"] as MilitaryManager).to_dict(),
		"behaviour": (world["behaviour"] as BehaviourManager).to_dict(),
		"training": (world["training"] as TrainingManager).to_dict(),
		"combat": (world["combat"] as CombatManager).to_dict(),
	}
	return JSON.parse_string(JSON.stringify(state))


func restore_world(seed_value: int, state: Dictionary) -> Dictionary:
	var world := make_world(seed_value)
	(world["society"] as PopulationManager).from_dict(state["society"])
	(world["military"] as MilitaryManager).from_dict(state["military"])
	(world["behaviour"] as BehaviourManager).from_dict(state["behaviour"])
	(world["training"] as TrainingManager).from_dict(state["training"])
	(world["combat"] as CombatManager).from_dict(state["combat"])
	return world


func fight_world(seed_value: int) -> Dictionary:
	var world := make_world(seed_value)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var combat: CombatManager = world["combat"]
	for pid in [1, 2, 3, 4]:
		military.mobilize_militia(pid)
	give_equipment(world, 1, &"weapon_sword")
	give_equipment(world, 1, &"shield_wooden")
	give_equipment(world, 1, &"armor_gambeson")
	give_equipment(world, 2, &"weapon_spear")
	give_equipment(world, 2, &"armor_gambeson")
	give_equipment(world, 3, &"weapon_bow")
	give_equipment(world, 4, &"weapon_club")
	society.persons[1].combat_skills[&"melee"] = 50.0
	society.persons[2].combat_skills[&"melee"] = 40.0
	society.persons[3].combat_skills[&"archery"] = 45.0
	society.persons[4].combat_skills[&"melee"] = 30.0
	society.persons[1].combat_skills[&"leadership"] = 60.0
	for pid in [1, 2, 3, 4]:
		set_attrs(society.persons[pid], {"strength": 70, "speed": 60, "resilience": 60})
	for pid in [5, 6, 7, 8]:
		society.persons[pid].age = 10
	combat.call_to_arms()
	combat.create_squad([1, 2, 3, 4])
	combat.start_encounter("bandits", [{"kind": "bandit", "count": 2}, {"kind": "bandit_archer", "count": 1}])
	return world


func test_save_load_mid_fight() -> void:
	var world_a := fight_world(16)
	var combat_a: CombatManager = world_a["combat"]
	var society_a: PopulationManager = world_a["society"]
	combat_a.advance(1.5)
	var squad_id := int((combat_a.squads[1] as Dictionary)["id"])
	combat_a.set_squad_formation(squad_id, &"loose")
	combat_a.issue_order(2, &"hold")
	combat_a.set_stance(3, &"defensive")
	combat_a.advance(0.5)
	society_a.persons[4].health = 42.0
	var enc_a: Dictionary = combat_a.active_encounter()
	check(not enc_a.is_empty(), "fight is running before saving")
	check(str(enc_a["defenders"][2]["order"]) == "hold" and str(enc_a["defenders"][3]["stance"]) == "defensive", "orders and stances set before saving")
	check(str(enc_a["defenders"][1]["formation"]) == "loose", "formation set before saving")
	var state := snapshot(world_a)
	var world_b := restore_world(16, state)
	var combat_b: CombatManager = world_b["combat"]
	var society_b: PopulationManager = world_b["society"]
	var enc_b: Dictionary = combat_b.active_encounter()
	check(not enc_b.is_empty() and int(combat_b.active_encounter_id) == int(combat_a.active_encounter_id), "loaded fight keeps the encounter id")
	check(enc_b["defenders"].size() == enc_a["defenders"].size() and enc_b["enemies"].size() == enc_a["enemies"].size(), "loaded fight keeps both sides")
	var same_orders := true
	var same_state := true
	for pid in enc_a["defenders"]:
		var ea: Dictionary = enc_a["defenders"][pid]
		var eb: Dictionary = enc_b["defenders"].get(pid, {})
		if eb.is_empty():
			same_orders = false
			continue
		if str(ea["order"]) != str(eb["order"]) or str(ea["stance"]) != str(eb["stance"]) or str(ea["formation"]) != str(eb["formation"]):
			same_orders = false
		if not close(float(ea["morale"]), float(eb["morale"])) or not close(float(ea["pos"].x), float(eb["pos"].x)) or not close(float(ea["pos"].y), float(eb["pos"].y)):
			same_state = false
		if not close(float((society_a.persons[pid] as PersonData).health), float((society_b.persons[pid] as PersonData).health)):
			same_state = false
	check(same_orders, "loaded fight restores orders, stances and formations")
	check(same_state, "loaded fight restores positions, health and morale")
	check(close(float((society_b.persons[4] as PersonData).health), 42.0), "damaged health is restored through the society save")
	check(combat_b.mobilised.size() == combat_a.mobilised.size() and combat_b.squads.size() == 1, "mobilisation and squads restored")
	check(int((combat_b.squads[1] as Dictionary)["leader_id"]) == int((combat_a.squads[1] as Dictionary)["leader_id"]), "squad leader restored")
	# Continue both fights identically until they resolve.
	var identical := true
	for i in 480:
		combat_a.advance(0.25)
		combat_b.advance(0.25)
		var a_active := combat_a.active_encounter()
		var b_active := combat_b.active_encounter()
		if a_active.is_empty() != b_active.is_empty():
			identical = false
			break
		if a_active.is_empty():
			break
		for pid in a_active["defenders"]:
			var ea: Dictionary = a_active["defenders"][pid]
			var eb: Dictionary = b_active["defenders"][pid]
			if not close(float(ea["morale"]), float(eb["morale"])) or not close(float(ea["pos"].x), float(eb["pos"].x)) or not close(float(ea["pos"].y), float(eb["pos"].y)):
				identical = false
			if not close(float((society_a.persons[pid] as PersonData).health), float((society_b.persons[pid] as PersonData).health)):
				identical = false
		for eid in a_active["enemies"]:
			if not close(float(a_active["enemies"][eid]["health"]), float(b_active["enemies"][eid]["health"])):
				identical = false
		if not identical:
			break
	check(identical, "continuing the fight after load stays identical to the original")
	check(combat_a.active_encounter_id == combat_b.active_encounter_id, "both fights end at the same moment")
	check(combat_a.records.size() == combat_b.records.size() and combat_b.records.size() == 1, "both fights produce the same single record")
	if not combat_a.records.is_empty() and not combat_b.records.is_empty():
		check(str(combat_a.records[0]["outcome"]) == str(combat_b.records[0]["outcome"]), "both fights have the same outcome")
		check(int(combat_a.records[0]["dead"]) == int(combat_b.records[0]["dead"]) and int(combat_a.records[0]["wounded"]) == int(combat_b.records[0]["wounded"]), "both fights have the same dead and wounded")
	free_world(world_a)
	free_world(world_b)


# ------------------------------------------------------------------ 15. determinism

func run_fight_summary(seed_value: int) -> Dictionary:
	var world := fight_world(seed_value)
	var combat: CombatManager = world["combat"]
	var society: PopulationManager = world["society"]
	run_until_resolved(combat, 120.0)
	var record: Dictionary = combat.records[combat.records.size() - 1] if not combat.records.is_empty() else {}
	var healths: Array = []
	for pid in [1, 2, 3, 4]:
		healths.append(snappedf(float((society.persons[pid] as PersonData).health), 0.001))
	var result := {"record": record.duplicate(true), "healths": healths}
	free_world(world)
	return result


func test_determinism() -> void:
	var a := run_fight_summary(17)
	var b := run_fight_summary(17)
	check(str(a["record"].get("outcome", "")) == str(b["record"].get("outcome", "")), "same seed and orders give the same fight outcome")
	check(a["healths"] == b["healths"], "same seed and orders give the same survivor health")
	check(int(a["record"].get("dead", -1)) == int(b["record"].get("dead", -2)) and int(a["record"].get("wounded", -1)) == int(b["record"].get("wounded", -2)), "same seed gives the same casualties")


func _init() -> void:
	test_catalog_and_rules()
	test_roles_and_gear()
	test_call_to_arms_eligibility()
	test_call_and_stand_down_ten_cycles()
	test_muster_and_activities()
	test_encounter_combat()
	test_morale_flee_rally()
	test_down_wounds_death_scar()
	test_squads_orders_stances_formations()
	test_training_building_and_courses()
	test_training_gain_cap_instructor()
	test_training_work_share_and_drill()
	test_training_decay()
	test_save_load_mid_fight()
	test_determinism()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
