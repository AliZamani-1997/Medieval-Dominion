class_name CombatManager
extends Node
## Character Behaviour System §5-§6 (S11): call to arms and militia mobilisation, carried
## items -> fighting role and combat values, the combat formulas, morale, down / wounds /
## death, orders, stances, squads and formations, and save/load of a fight in progress.
## Works on existing Society persons (never a second person record); soldier service stays
## in MilitaryManager and items in EquipmentManager. Combat never creates goods or money.

signal encounter_started(encounter_id: int)
signal encounter_ended(encounter_id: int, outcome: String)
signal call_to_arms_raised(result: Dictionary)
signal militia_stood_down(result: Dictionary)

const POLICY_PATH := "res://resources/military/combat/combat_policy.tres"
const WEAPON_DIR := "res://resources/military/combat/weapons"
const SHIELD_DIR := "res://resources/military/combat/shields"
const ARMOR_DIR := "res://resources/military/combat/armor"
const MAX_RECORDS := 100
const MAX_EVENTS := 100
const ENEMY_ID_BASE := 10001
const ENEMY_FLEE_MORALE := 25.0
const AVOID_DISTANCE := 5.0
const FOLLOW_DISTANCE := 2.0
## Gear a fighter without a hand weapon fetches from the government armoury (empty slots only).
const ARMOURY_LOADOUT: Array[Dictionary] = [
	{"slot": &"MAIN_HAND", "definition_id": &"weapon_spear"},
	{"slot": &"OFF_HAND", "definition_id": &"shield_wooden"},
	{"slot": &"BODY", "definition_id": &"armor_gambeson"},
	{"slot": &"HEAD", "definition_id": &"helmet_iron"},
]

var society: PopulationManager
var military: MilitaryManager
var behaviour: BehaviourManager
var training: TrainingManager
var policy: CombatPolicy
var weapons: Dictionary = {}            # StringName -> WeaponProfile
var shields: Dictionary = {}            # StringName -> ShieldProfile
var armors: Dictionary = {}             # StringName -> ArmorProfile
var weapon_by_definition: Dictionary = {}   # definition / tool id -> weapon profile id
var shield_by_definition: Dictionary = {}   # equipment definition id -> shield profile id
var armor_by_definition: Dictionary = {}    # equipment definition id -> armor profile id
var rng := RandomNumberGenerator.new()
## person_id -> {"role", "phase", "home_defence", "muster_remaining", "fetched", "professional"}
var mobilised: Dictionary = {}
## int encounter id -> encounter dictionary.
var encounters: Dictionary = {}
var active_encounter_id: int = -1
var next_encounter_id: int = 1
## int squad id -> {"id", "member_ids", "leader_id", "formation", "order", "stance"}
var squads: Dictionary = {}
var next_squad_id: int = 1
var records: Array[Dictionary] = []
var _accum: float = 0.0


# ------------------------------------------------------------------ setup

func setup(society_ref: PopulationManager, military_ref: MilitaryManager,
		behaviour_ref: BehaviourManager, seed_value: int = 1) -> void:
	society = society_ref
	military = military_ref
	behaviour = behaviour_ref
	rng.seed = seed_value * 5231 + 17
	_load_catalog()


func _load_catalog() -> void:
	weapons.clear()
	shields.clear()
	armors.clear()
	weapon_by_definition.clear()
	shield_by_definition.clear()
	armor_by_definition.clear()
	policy = load(POLICY_PATH) as CombatPolicy
	if policy == null:
		policy = CombatPolicy.new()
	for path in _tres_paths(WEAPON_DIR):
		var weapon := load(path) as WeaponProfile
		if weapon == null:
			continue
		weapons[weapon.id] = weapon
		for def_id in weapon.definition_ids:
			weapon_by_definition[def_id] = weapon.id
	for path in _tres_paths(SHIELD_DIR):
		var shield := load(path) as ShieldProfile
		if shield == null:
			continue
		shields[shield.id] = shield
		for def_id in shield.definition_ids:
			shield_by_definition[def_id] = shield.id
	for path in _tres_paths(ARMOR_DIR):
		var armor := load(path) as ArmorProfile
		if armor == null:
			continue
		armors[armor.id] = armor
		for def_id in armor.definition_ids:
			armor_by_definition[def_id] = armor.id


func _tres_paths(dir_path: String) -> Array[String]:
	var paths: Array[String] = []
	var files := DirAccess.get_files_at(dir_path)
	if files == null:
		return paths
	var sorted_files: Array[String] = []
	for file_name in files:
		if file_name.ends_with(".tres"):
			sorted_files.append(file_name)
	sorted_files.sort()
	for file_name in sorted_files:
		paths.append("%s/%s" % [dir_path, file_name])
	return paths


# ------------------------------------------------------------------ carried items -> role and values

func gear_for(person_id: int) -> Dictionary:
	## Resolves what the person carries right now into the §5.3 role and §5.4/§5.5 values:
	## hand weapon (or work tool, or fists), shield, body armour and helmet.
	var result := {
		"weapon_id": &"fists", "shield_id": &"", "body_id": &"", "has_helmet": false,
		"role": CombatRules.ROLE_MILITIA, "protection": 0.0, "block": 0.0, "missile_block": 0.0,
		"speed_penalty": 0.0, "quality": 1.0, "condition": 1.0, "has_shield": false,
		"has_body_armour": false, "equipped_count": 0,
	}
	if society == null:
		return result
	var person: PersonData = society.persons.get(person_id)
	if person == null:
		return result
	var items: Dictionary = {}
	if military != null:
		items = military.equipment.loadout_summary(person_id).get("items", {})
	var main: Dictionary = items.get(&"MAIN_HAND", {})
	if not main.is_empty():
		var def_id := StringName(str(main.get("definition_id", "")))
		if weapon_by_definition.has(def_id):
			result["weapon_id"] = weapon_by_definition[def_id]
			result["quality"] = float(main.get("quality", 1.0))
			result["condition"] = clampf(float(main.get("condition_ratio", 1.0)), 0.0, 1.0)
			result["equipped_count"] = int(result["equipped_count"]) + 1
	if result["weapon_id"] == &"fists" and person.tool_instance_id >= 0 \
			and society.items.has(person.tool_instance_id):
		var tool: ItemInstance = society.items[person.tool_instance_id]
		if tool.custodian_person_id == person_id and tool.condition > 0.0 \
				and weapon_by_definition.has(tool.definition_id):
			result["weapon_id"] = weapon_by_definition[tool.definition_id]
			result["quality"] = tool.quality
			result["condition"] = clampf(tool.condition, 0.0, 1.0)
			result["equipped_count"] = int(result["equipped_count"]) + 1
	var off: Dictionary = items.get(&"OFF_HAND", {})
	if not off.is_empty():
		var shield_def := StringName(str(off.get("definition_id", "")))
		if shield_by_definition.has(shield_def):
			var shield_id: StringName = shield_by_definition[shield_def]
			var shield: ShieldProfile = shields.get(shield_id)
			if shield != null:
				result["shield_id"] = shield_id
				result["has_shield"] = true
				result["block"] = shield.block
				result["missile_block"] = shield.missile_block
				result["speed_penalty"] = float(result["speed_penalty"]) + shield.speed_penalty
				result["equipped_count"] = int(result["equipped_count"]) + 1
	var body: Dictionary = items.get(&"BODY", {})
	var body_protection := 0.0
	if not body.is_empty():
		var body_def := StringName(str(body.get("definition_id", "")))
		if armor_by_definition.has(body_def):
			var armor: ArmorProfile = armors.get(armor_by_definition[body_def])
			if armor != null and armor.slot == &"BODY":
				result["body_id"] = armor.id
				result["has_body_armour"] = true
				body_protection = armor.protection
				result["speed_penalty"] = float(result["speed_penalty"]) + armor.speed_penalty
				result["equipped_count"] = int(result["equipped_count"]) + 1
	var head: Dictionary = items.get(&"HEAD", {})
	var helmet_protection := 0.0
	if not head.is_empty():
		var head_def := StringName(str(head.get("definition_id", "")))
		if armor_by_definition.has(head_def):
			var helmet: ArmorProfile = armors.get(armor_by_definition[head_def])
			if helmet != null and helmet.slot == &"HEAD":
				result["has_helmet"] = true
				helmet_protection = helmet.protection
				result["speed_penalty"] = float(result["speed_penalty"]) + helmet.speed_penalty
				result["equipped_count"] = int(result["equipped_count"]) + 1
	var cap := policy.protection_cap if policy != null else 0.65
	result["protection"] = clampf(body_protection + helmet_protection, 0.0, cap)
	result["role"] = CombatRules.role_for(result["weapon_id"], bool(result["has_shield"]))
	return result


func role_of(person_id: int) -> StringName:
	## Fighting role from the items carried right now (§5.3); changes with the items.
	return gear_for(person_id)["role"]


func _weapon_of(gear: Dictionary) -> WeaponProfile:
	var weapon_id: StringName = gear.get("weapon_id", &"fists")
	var weapon: WeaponProfile = weapons.get(weapon_id)
	if weapon == null:
		weapon = weapons.get(&"fists")
	return weapon


func combat_skill(person_id: int, skill_id: StringName) -> float:
	## Combat skill 0..100 (Melee, Archery, Defence, ...) from the person's training record.
	var person: PersonData = society.persons.get(person_id) if society != null else null
	if person == null:
		return 0.0
	return float(person.combat_skills.get(skill_id, 0.0))


func _discipline(person: PersonData) -> float:
	var value := float(person.combat_skills.get(CombatRules.SKILL_DISCIPLINE, 0.0))
	if military != null:
		var profile := military.active_profile(person.id)
		if profile != null:
			value = maxf(value, profile.military_attr("discipline"))
	return value


func _leadership(person: PersonData) -> float:
	var value := float(person.combat_skills.get(CombatRules.SKILL_LEADERSHIP, 0.0))
	if military != null:
		var profile := military.active_profile(person.id)
		if profile != null:
			value = maxf(value, profile.military_attr("leadership"))
	return value


# ------------------------------------------------------------------ call to arms (§5.1, §5.2)

func refusal_reason(person: PersonData) -> String:
	## §5.1: children and youth under 18, pregnant, seriously ill or wounded people never fight.
	if person == null or not person.alive or person.departed:
		return "unavailable"
	if person.age < policy.fight_min_age:
		return "child"
	if person.pregnant:
		return "pregnant"
	if person.wounded:
		return "wounded"
	if person.health < policy.fight_min_health:
		return "health"
	return ""


func can_fight(person: PersonData) -> bool:
	## Adults 18-54 with health >= 40 (not wounded, not pregnant) may answer as fighters.
	return refusal_reason(person) == "" and person.age < policy.elder_age


func call_to_arms(person_ids: Array = []) -> Dictionary:
	## The player rings the village bell or selects people and presses To arms. Status changes
	## at once: fighters with a weapon in hand rally immediately, unarmed fighters fetch
	## armoury gear first (2-8 s), adults 55+ defend near home, everyone else shelters.
	var result := {"ok": true, "called": 0, "fighters": [], "home_defence": [], "sheltered": {},
		"armed": 0, "already": 0}
	if society == null or policy == null:
		result["ok"] = false
		return result
	var candidates: Array = []
	if person_ids.is_empty():
		for pid in society.persons:
			candidates.append(int(pid))
		candidates.sort()
	else:
		for pid in person_ids:
			candidates.append(int(pid))
	for pid in candidates:
		var person: PersonData = society.persons.get(pid)
		if person == null or not person.alive or person.departed:
			continue
		if mobilised.has(pid):
			result["already"] = int(result["already"]) + 1
			continue
		var reason := refusal_reason(person)
		if reason != "":
			result["sheltered"][pid] = reason
			continue
		if person.age >= policy.elder_age:
			_mobilise_home_defender(person)
			result["home_defence"].append(pid)
			continue
		if policy.keep_one_parent_home and _must_keep_parent_home(person):
			result["sheltered"][pid] = "parent_home"
			continue
		var fighter := _mobilise_fighter(person)
		if not bool(fighter.get("ok", false)):
			result["sheltered"][pid] = str(fighter.get("reason", "refused"))
			continue
		result["fighters"].append(pid)
		result["called"] = int(result["called"]) + 1
		if int(fighter.get("fetched", 0)) > 0:
			result["armed"] = int(result["armed"]) + 1
	society.record_chronicle(-1, "call_to_arms",
		"The call to arms was raised: %d to the rally point, %d defending home, %d sheltered."
		% [int(result["called"]), (result["home_defence"] as Array).size(),
			(result["sheltered"] as Dictionary).size()])
	call_to_arms_raised.emit(result)
	return result


func _must_keep_parent_home(person: PersonData) -> bool:
	## Optional policy: keep one parent of young children at home when the other already answers.
	if person.partner_id < 0:
		return false
	var partner: PersonData = society.persons.get(person.partner_id)
	if partner == null or not partner.alive or partner.departed:
		return false
	if not mobilised.has(partner.id):
		return false
	if bool((mobilised[partner.id] as Dictionary).get("home_defence", false)):
		return false
	var household := society.household_of(person)
	if household == null:
		return false
	for member_id in household.member_ids:
		var member: PersonData = society.persons.get(member_id)
		if member != null and member.alive and not member.departed and member.age < policy.young_child_age:
			return true
	return false


func _mobilise_home_defender(person: PersonData) -> void:
	mobilised[person.id] = {"role": CombatRules.ROLE_MILITIA, "phase": "home", "home_defence": true,
		"muster_remaining": 0.0, "fetched": 0, "professional": false}
	if behaviour != null:
		behaviour.issue_command(person.id, {"type": "to_arms", "phase": "home",
			"role": "militia", "home_defence": true})


func _mobilise_fighter(person: PersonData) -> Dictionary:
	var professional := false
	if military != null:
		if military.active_profile(person.id) == null:
			var res := military.mobilize_militia(person.id)
			if not bool(res.get("ok", false)):
				return {"ok": false, "reason": str(res.get("reason", "mobilize_refused")), "fetched": 0}
		else:
			professional = military.is_professional_active(person.id)
	var gear := gear_for(person.id)
	var fetched := 0
	if gear["weapon_id"] == &"fists":
		fetched = _fetch_armoury_gear(person.id)
		gear = gear_for(person.id)
	var muster := 0.0
	if fetched > 0:
		muster = minf(policy.gear_max_seconds,
			policy.gear_base_seconds + policy.gear_seconds_per_piece * float(fetched))
	var phase := "muster" if muster > 0.0 else "rally"
	mobilised[person.id] = {"role": gear["role"], "phase": phase, "home_defence": false,
		"muster_remaining": muster, "fetched": fetched, "professional": professional}
	if behaviour != null:
		behaviour.issue_command(person.id, {"type": "to_arms", "phase": phase,
			"role": String(gear["role"]), "home_defence": false})
	if active_encounter_id >= 0 and encounters.has(active_encounter_id) and muster <= 0.0:
		var enc: Dictionary = encounters[active_encounter_id]
		if bool(enc.get("active", false)):
			_join_encounter(enc, person)
	return {"ok": true, "reason": "", "fetched": fetched}


func _fetch_armoury_gear(person_id: int) -> int:
	## Fetches government armoury gear into empty slots only; private or in-hand items stay.
	var count := 0
	if military == null:
		return 0
	var loadout := military.equipment.get_loadout(person_id)
	var assigned: Dictionary = loadout.assigned_instances if loadout != null else {}
	for entry in ARMOURY_LOADOUT:
		var slot: StringName = entry["slot"]
		if assigned.has(slot):
			continue
		var definition_id: StringName = entry["definition_id"]
		var instance_id := military.equipment.find_available_instance(definition_id, "government", 0)
		if instance_id >= 0 and military.assign_equipment(person_id, instance_id, slot):
			count += 1
	return count


func stand_down_arms(person_ids: Array = []) -> Dictionary:
	## Stand down: orders end, the previous mode returns, government gear goes back to the
	## armoury, militia compensation is settled once and everyone resumes their job.
	var result := {"ok": true, "stood_down": 0, "gear_returned": 0, "compensation": 0}
	if society == null:
		result["ok"] = false
		return result
	var targets: Array = []
	if person_ids.is_empty():
		for pid in mobilised:
			targets.append(int(pid))
	else:
		for pid in person_ids:
			targets.append(int(pid))
	targets.sort()
	for pid in targets:
		if not mobilised.has(pid):
			continue
		result["gear_returned"] = int(result["gear_returned"]) + _government_items_carried(pid)
		if behaviour != null:
			behaviour.stand_down(pid)
		if military != null and military.is_militia_active(pid):
			var res := military.demobilize_militia(pid)
			if bool(res.get("ok", false)):
				result["compensation"] = int(result["compensation"]) + int(res.get("compensation", 0))
		mobilised.erase(pid)
		result["stood_down"] = int(result["stood_down"]) + 1
		_leave_encounter(pid)
	society.record_chronicle(-1, "stand_down",
		"The militia stood down: %d returned to work." % int(result["stood_down"]))
	militia_stood_down.emit(result)
	return result


func _government_items_carried(person_id: int) -> int:
	if military == null:
		return 0
	var count := 0
	var loadout := military.equipment.get_loadout(person_id)
	if loadout == null:
		return 0
	for slot in loadout.assigned_instances:
		var inst: EquipmentInstance = military.equipment.get_instance(int(loadout.assigned_instances[slot]))
		if inst != null and inst.owner_type == "government":
			count += 1
	return count


# ------------------------------------------------------------------ encounters

func start_encounter(kind: String = "raid", enemy_specs: Array = []) -> Dictionary:
	## Starts a small-scale defence: mobilised fighters at the rally point, adults 55+ at
	## home, professional soldiers always ready, against wolves, boar or bandits.
	if society == null or policy == null:
		return {"ok": false, "reason": "not_setup", "encounter_id": -1}
	if active_encounter_id >= 0 and encounters.has(active_encounter_id) \
			and bool((encounters[active_encounter_id] as Dictionary).get("active", false)):
		return {"ok": false, "reason": "encounter_active", "encounter_id": active_encounter_id}
	var specs: Array = enemy_specs
	if specs.is_empty():
		specs = [{"kind": "bandit", "count": 2}]
	var defender_ids := _defender_ids_for_encounter()
	if defender_ids.is_empty():
		return {"ok": false, "reason": "no_defenders", "encounter_id": -1}
	var enc := {
		"id": next_encounter_id, "kind": kind, "started": society.treasury.season_label,
		"elapsed": 0.0, "tick": 0, "active": true, "resolved": false, "outcome": "",
		"defending_home": true, "defenders": {}, "enemies": {},
		"next_enemy_id": ENEMY_ID_BASE, "events": [],
	}
	next_encounter_id += 1
	var enemy_index := 0
	for spec in specs:
		var kind_name := str(spec.get("kind", "bandit"))
		var count := int(spec.get("count", 1))
		var profile: Dictionary = policy.hostile_profiles.get(kind_name, {})
		for i in count:
			var enemy_id := int(enc["next_enemy_id"])
			enc["next_enemy_id"] = enemy_id + 1
			var hp := float(profile.get("health", 60.0))
			var y := (float(enemy_index) - 1.5) * 1.4
			enc["enemies"][enemy_id] = {
				"kind": kind_name, "name": str(profile.get("name", kind_name.capitalize())),
				"pos": Vector2(policy.enemy_start_distance, y), "facing": Vector2(-1, 0),
				"health": hp, "max_health": hp, "damage": float(profile.get("damage", 12.0)),
				"reach": float(profile.get("reach", 1.0)),
				"attack_seconds": float(profile.get("attack_seconds", 1.4)),
				"skill": float(profile.get("skill", 30.0)),
				"resilience": float(profile.get("resilience", 30.0)),
				"speed": float(profile.get("speed", 4.5)),
				"morale": float(profile.get("morale", 60.0)),
				"armour": float(profile.get("armour", 0.0)),
				"ranged": bool(profile.get("ranged", false)),
				"cooldown": 0.0, "target_id": -1, "down": false, "fled": false,
			}
			enemy_index += 1
	var slot := 0
	for pid in defender_ids:
		var person: PersonData = society.persons.get(pid)
		if person == null:
			continue
		enc["defenders"][pid] = _make_defender_entry(person, enc, slot)
		slot += 1
	encounters[int(enc["id"])] = enc
	active_encounter_id = int(enc["id"])
	for pid in _sorted_keys(enc["defenders"]):
		var m: Dictionary = mobilised.get(pid, {})
		if not m.is_empty() and not bool(m.get("home_defence", false)):
			m["phase"] = "fight"
			var person: PersonData = society.persons.get(pid)
			if person != null and not person.command.is_empty() \
					and str(person.command.get("type", "")) == "to_arms":
				person.command["phase"] = "fight"
	_event(enc, "The fight begins: %d defenders against %d hostiles." % [
		(enc["defenders"] as Dictionary).size(), (enc["enemies"] as Dictionary).size()])
	society.record_chronicle(-1, "battle", "A %s: %d defenders faced %d hostiles." % [
		kind, (enc["defenders"] as Dictionary).size(), (enc["enemies"] as Dictionary).size()])
	encounter_started.emit(int(enc["id"]))
	return {"ok": true, "reason": "", "encounter_id": int(enc["id"]),
		"defenders": _sorted_keys(enc["defenders"]), "enemies": (enc["enemies"] as Dictionary).size()}


func _defender_ids_for_encounter() -> Array:
	var ids: Array = []
	for pid in mobilised:
		var entry: Dictionary = mobilised[pid]
		if bool(entry.get("home_defence", false)) or float(entry.get("muster_remaining", 0.0)) <= 0.0:
			ids.append(int(pid))
	if military != null:
		for pid in military.active_by_person:
			if military.is_professional_active(int(pid)) and not ids.has(int(pid)):
				ids.append(int(pid))
	ids.sort()
	return ids


func _make_defender_entry(person: PersonData, enc: Dictionary, slot: int) -> Dictionary:
	var m: Dictionary = mobilised.get(person.id, {})
	var home_defence := not m.is_empty() and bool(m.get("home_defence", false))
	var gear := gear_for(person.id)
	var squad := squad_of(person.id)
	var formation: StringName = CombatRules.FORMATION_LINE
	var leader_id := -1
	if not squad.is_empty():
		formation = squad["formation"]
		leader_id = int(squad["leader_id"])
	var discipline := _discipline(person)
	var morale := CombatRules.starting_morale(person.spirit, discipline, policy)
	if bool(enc.get("defending_home", true)):
		morale = minf(100.0, morale + policy.morale_defending_home)
	var spacing := policy.defender_spacing
	var pos := Vector2(-float(slot % 3) * spacing, (floorf(float(slot) / 3.0) - 0.5) * spacing)
	if home_defence:
		pos = Vector2(-policy.home_defence_distance, 0.0)
	var weapon := _weapon_of(gear)
	return {
		"pos": pos, "facing": Vector2(1, 0), "morale": morale, "cooldown": 0.0, "target_id": -1,
		"order": CombatRules.ORDER_HOLD if home_defence else CombatRules.ORDER_ATTACK,
		"stance": CombatRules.STANCE_HOLD_GROUND if home_defence else CombatRules.STANCE_AGGRESSIVE,
		"formation": formation, "leader_id": leader_id, "home_defence": home_defence,
		"down": false, "fled": false, "left": false, "rally_timer": 0.0, "gear": gear,
		"ammo": int(weapon.ammo if weapon != null else 0), "attacks": 0, "hits": 0,
		"damage_dealt": 0.0, "damage_taken": 0.0, "flags": {}, "discipline": discipline,
	}


func _join_encounter(enc: Dictionary, person: PersonData) -> void:
	if enc["defenders"].has(person.id):
		return
	var slot := (enc["defenders"] as Dictionary).size()
	enc["defenders"][person.id] = _make_defender_entry(person, enc, slot)
	var m: Dictionary = mobilised.get(person.id, {})
	if not m.is_empty() and not bool(m.get("home_defence", false)):
		m["phase"] = "fight"
		if not person.command.is_empty() and str(person.command.get("type", "")) == "to_arms":
			person.command["phase"] = "fight"


func _leave_encounter(person_id: int) -> void:
	if active_encounter_id < 0 or not encounters.has(active_encounter_id):
		return
	var enc: Dictionary = encounters[active_encounter_id]
	if not bool(enc.get("active", false)):
		return
	var defenders: Dictionary = enc["defenders"]
	if not defenders.has(person_id):
		return
	(defenders[person_id] as Dictionary)["left"] = true
	if _outcome(enc) != "":
		_finish_encounter(enc, _outcome(enc))


func end_encounter() -> bool:
	## Ends the active fight (stand down / retreat); the fight is resolved once.
	if active_encounter_id < 0 or not encounters.has(active_encounter_id):
		return false
	var enc: Dictionary = encounters[active_encounter_id]
	if not bool(enc.get("active", false)):
		return false
	_finish_encounter(enc, "ended")
	return true


func active_encounter() -> Dictionary:
	if active_encounter_id < 0:
		return {}
	var enc: Dictionary = encounters.get(active_encounter_id, {})
	if enc.is_empty() or not bool(enc.get("active", false)):
		return {}
	return enc


func advance(delta: float) -> void:
	## Simulation-time progress: gear mustering and the fixed-tick encounter simulation.
	if society == null or policy == null or delta <= 0.0:
		return
	_advance_mustering(delta)
	var enc := active_encounter()
	if enc.is_empty():
		_accum = 0.0
		return
	_accum += delta
	var tick := policy.tick_seconds if policy.tick_seconds > 0.0 else 0.25
	var guard := 0
	while _accum >= tick - 0.000001 and guard < 64:
		_accum -= tick
		guard += 1
		if not bool(enc.get("active", false)):
			break
		_tick_encounter(enc)
	if not bool(enc.get("active", false)):
		_accum = 0.0


func _advance_mustering(delta: float) -> void:
	var ids: Array = []
	for pid in mobilised:
		ids.append(int(pid))
	ids.sort()
	for pid in ids:
		var entry: Dictionary = mobilised[pid]
		var remaining := float(entry.get("muster_remaining", 0.0))
		if remaining <= 0.0:
			continue
		remaining = maxf(0.0, remaining - delta)
		entry["muster_remaining"] = remaining
		if remaining > 0.0 or bool(entry.get("home_defence", false)):
			continue
		entry["phase"] = "rally"
		var person: PersonData = society.persons.get(pid)
		if person != null and not person.command.is_empty() \
				and str(person.command.get("type", "")) == "to_arms":
			person.command["phase"] = "rally"
		var enc := active_encounter()
		if not enc.is_empty() and person != null and person.alive and not person.departed:
			_join_encounter(enc, person)


func _tick_encounter(enc: Dictionary) -> void:
	var dt := policy.tick_seconds if policy.tick_seconds > 0.0 else 0.25
	enc["elapsed"] = float(enc.get("elapsed", 0.0)) + dt
	enc["tick"] = int(enc.get("tick", 0)) + 1
	var defenders: Dictionary = enc["defenders"]
	var enemies: Dictionary = enc["enemies"]
	for pid in defenders:
		var entry: Dictionary = defenders[pid]
		entry["cooldown"] = maxf(0.0, float(entry.get("cooldown", 0.0)) - dt)
	for eid in enemies:
		var enemy: Dictionary = enemies[eid]
		enemy["cooldown"] = maxf(0.0, float(enemy.get("cooldown", 0.0)) - dt)
	_update_morale(enc, dt)
	var outcome := _outcome(enc)
	if outcome != "":
		_finish_encounter(enc, outcome)
		return
	for pid in _sorted_keys(defenders):
		var entry: Dictionary = defenders[pid]
		if bool(entry.get("down", false)) or bool(entry.get("fled", false)) or bool(entry.get("left", false)):
			continue
		var person: PersonData = society.persons.get(pid)
		if person == null or not person.alive or person.departed:
			entry["left"] = true
			continue
		_act_defender(enc, pid, entry, dt)
	for eid in _sorted_keys(enemies):
		var enemy: Dictionary = enemies[eid]
		if bool(enemy.get("down", false)) or bool(enemy.get("fled", false)):
			continue
		_act_enemy(enc, eid, enemy, dt)
	outcome = _outcome(enc)
	if outcome != "":
		_finish_encounter(enc, outcome)


func _standing_defenders(enc: Dictionary) -> int:
	var count := 0
	var defenders: Dictionary = enc["defenders"]
	for pid in defenders:
		var entry: Dictionary = defenders[pid]
		if bool(entry.get("down", false)) or bool(entry.get("fled", false)) or bool(entry.get("left", false)):
			continue
		var person: PersonData = society.persons.get(int(pid))
		if person == null or not person.alive or person.departed:
			continue
		count += 1
	return count


func _standing_enemies(enc: Dictionary) -> int:
	var count := 0
	var enemies: Dictionary = enc["enemies"]
	for eid in enemies:
		var enemy: Dictionary = enemies[eid]
		if not bool(enemy.get("down", false)) and not bool(enemy.get("fled", false)):
			count += 1
	return count


func _outcome(enc: Dictionary) -> String:
	if _standing_enemies(enc) == 0:
		return "victory"
	if _standing_defenders(enc) == 0:
		return "defeat"
	return ""


func _update_morale(enc: Dictionary, dt: float) -> void:
	var defenders: Dictionary = enc["defenders"]
	var n_def := _standing_defenders(enc)
	var n_en := _standing_enemies(enc)
	var leader_ids: Dictionary = {}
	for pid in defenders:
		var entry: Dictionary = defenders[pid]
		var lid := int(entry.get("leader_id", -1))
		if lid >= 0 and not bool(entry.get("down", false)) and not bool(entry.get("fled", false)) \
				and not bool(entry.get("left", false)) and defenders.has(lid):
			leader_ids[lid] = true
	for pid in _sorted_keys(defenders):
		var entry: Dictionary = defenders[pid]
		if bool(entry.get("left", false)) or bool(entry.get("down", false)):
			continue
		var person: PersonData = society.persons.get(pid)
		if person == null or not person.alive or person.departed:
			continue
		var flags: Dictionary = entry["flags"]
		var morale := float(entry.get("morale", 0.0))
		if bool(entry.get("fled", false)):
			# Fleeing people can rally after 10 s near a leader (§5.6).
			if _leader_near(pid, entry, defenders, leader_ids):
				entry["rally_timer"] = float(entry.get("rally_timer", 0.0)) + dt
				if float(entry["rally_timer"]) >= policy.rally_seconds:
					entry["fled"] = false
					entry["rally_timer"] = 0.0
					entry["morale"] = maxf(morale, policy.morale_flee_threshold)
					flags["leader_near"] = true
					_event(enc, "%s rallies to the leader" % person.name)
			else:
				entry["rally_timer"] = 0.0
			continue
		if n_def > 0 and n_en >= int(ceil(policy.outnumbered_ratio * float(n_def))) \
				and not flags.has("outnumbered"):
			morale += policy.morale_outnumbered
			flags["outnumbered"] = true
			_event(enc, "%s is outnumbered" % person.name)
		if person.health < policy.low_health_threshold and not flags.has("low_health"):
			morale += policy.morale_low_health
			flags["low_health"] = true
			_event(enc, "%s is badly hurt" % person.name)
		if not flags.has("leader_near") and _leader_near(pid, entry, defenders, leader_ids):
			morale += policy.morale_leader_near
			flags["leader_near"] = true
		morale = clampf(morale, 0.0, 100.0)
		entry["morale"] = morale
		if morale < policy.morale_flee_threshold:
			entry["fled"] = true
			entry["rally_timer"] = 0.0
			_event(enc, "%s breaks and flees to shelter" % person.name)


func _leader_near(pid: int, entry: Dictionary, defenders: Dictionary, leader_ids: Dictionary) -> bool:
	var leader_id := int(entry.get("leader_id", -1))
	if leader_id < 0 or leader_id == pid or not leader_ids.has(leader_id):
		return false
	var leader: Dictionary = defenders.get(leader_id, {})
	if leader.is_empty():
		return false
	return (leader["pos"] as Vector2).distance_to(entry["pos"]) <= policy.leader_radius


func _act_defender(enc: Dictionary, pid: int, entry: Dictionary, dt: float) -> void:
	var person: PersonData = society.persons.get(pid)
	if person == null:
		return
	var enemies: Dictionary = enc["enemies"]
	var target_id := _nearest_enemy_id(entry["pos"], enemies)
	if target_id < 0:
		return
	var enemy: Dictionary = enemies[target_id]
	entry["target_id"] = target_id
	var gear: Dictionary = entry["gear"]
	var weapon := _weapon_of(gear)
	if weapon.ranged and int(entry.get("ammo", 0)) <= 0:
		gear = gear.duplicate(true)
		gear["weapon_id"] = &"fists"
		entry["gear"] = gear
		weapon = _weapon_of(gear)
	var pos: Vector2 = entry["pos"]
	var target_pos: Vector2 = enemy["pos"]
	var dist := pos.distance_to(target_pos)
	var reach := weapon.reach
	var order: StringName = StringName(str(entry.get("order", "attack")))
	var stance: StringName = StringName(str(entry.get("stance", "aggressive")))
	var dir := (target_pos - pos).normalized() if dist > 0.0001 else Vector2(1, 0)
	var move_dir := Vector2.ZERO
	var move_target := Vector2.INF
	match order:
		CombatRules.ORDER_HOLD, CombatRules.ORDER_GUARD:
			pass
		CombatRules.ORDER_RETREAT:
			move_target = Vector2(-policy.enemy_start_distance, pos.y)
		CombatRules.ORDER_FOLLOW:
			var leader: Dictionary = (enc["defenders"] as Dictionary).get(int(entry.get("leader_id", -1)), {})
			if not leader.is_empty():
				var leader_pos: Vector2 = leader["pos"]
				if pos.distance_to(leader_pos) > FOLLOW_DISTANCE:
					move_target = leader_pos
		CombatRules.ORDER_MOVE:
			if entry.has("order_pos"):
				move_target = entry["order_pos"]
		_:
			match stance:
				CombatRules.STANCE_HOLD_GROUND:
					pass
				CombatRules.STANCE_AVOID:
					if dist < AVOID_DISTANCE:
						move_dir = -dir
				CombatRules.STANCE_DEFENSIVE:
					if dist > reach + 1.0:
						move_dir = dir
				_:
					if dist > reach:
						move_dir = dir
	if move_target != Vector2.INF:
		var to_target := move_target - pos
		move_dir = to_target.normalized() if to_target.length() > 0.05 else Vector2.ZERO
	if move_dir != Vector2.ZERO:
		var formation: StringName = StringName(str(entry.get("formation", "line")))
		var speed := CombatRules.move_speed(person.attr("speed"), float(gear.get("speed_penalty", 0.0)),
			policy, formation)
		var step := speed * dt
		if order == CombatRules.ORDER_ATTACK and stance != CombatRules.STANCE_AVOID:
			step = minf(step, maxf(dist - reach, 0.0))
		pos += move_dir * step
		entry["pos"] = pos
		entry["facing"] = move_dir
	dist = pos.distance_to(target_pos)
	if dist <= reach + 0.001 and float(entry.get("cooldown", 0.0)) <= 0.0:
		_defender_attack(enc, pid, entry, target_id, enemy, weapon, person)


func _defender_attack(enc: Dictionary, pid: int, entry: Dictionary, _target_id: int,
		enemy: Dictionary, weapon: WeaponProfile, person: PersonData) -> void:
	entry["cooldown"] = weapon.attack_seconds
	entry["attacks"] = int(entry.get("attacks", 0)) + 1
	var gear: Dictionary = entry["gear"]
	var skill_id := CombatRules.skill_for_weapon(weapon)
	var attacker_skill := combat_skill(pid, skill_id)
	var chance := CombatRules.hit_chance(attacker_skill, float(enemy.get("skill", 30.0)), policy, false)
	entry["facing"] = ((enemy["pos"] as Vector2) - (entry["pos"] as Vector2)).normalized()
	if weapon.ranged:
		entry["ammo"] = maxi(0, int(entry.get("ammo", 0)) - 1)
	if training != null:
		training.record_use(pid, skill_id)
	if rng.randf() > chance:
		return
	entry["hits"] = int(entry.get("hits", 0)) + 1
	var protection := CombatRules.effective_protection(
		clampf(float(enemy.get("armour", 0.0)), 0.0, policy.protection_cap), weapon)
	var charging := CombatRules.CHARGING_ANIMALS.has(str(enemy.get("kind", "")))
	var dmg := CombatRules.damage(weapon.damage, person.attr("strength"), float(gear.get("quality", 1.0)),
		float(gear.get("condition", 1.0)), protection, float(enemy.get("resilience", 30.0)),
		policy, charging, weapon.charge_multiplier)
	enemy["health"] = maxf(0.0, float(enemy.get("health", 0.0)) - dmg)
	entry["damage_dealt"] = float(entry.get("damage_dealt", 0.0)) + dmg
	if float(enemy["health"]) <= 0.0:
		enemy["down"] = true
		_on_enemy_down(enc, pid, person, enemy)


func _on_enemy_down(enc: Dictionary, pid: int, person: PersonData, enemy: Dictionary) -> void:
	var kind := str(enemy.get("kind", "enemy"))
	var enemy_name := str(enemy.get("name", kind.capitalize()))
	_event(enc, "%s fells a %s" % [person.name, enemy_name])
	society.record_chronicle(pid, "battle", "%s felled a %s in battle" % [person.name, enemy_name])
	if kind == "wolf" and not person.titles.has("Wolfslayer"):
		society.award_title(pid, "Wolfslayer")
	var enemies: Dictionary = enc["enemies"]
	for eid in _sorted_keys(enemies):
		var other: Dictionary = enemies[eid]
		if bool(other.get("down", false)) or bool(other.get("fled", false)):
			continue
		if (other["pos"] as Vector2).distance_to(enemy["pos"]) <= policy.ally_fall_radius:
			other["morale"] = float(other.get("morale", 60.0)) - 10.0
			if float(other["morale"]) < ENEMY_FLEE_MORALE:
				other["fled"] = true
				_event(enc, "A %s flees" % str(other.get("name", "hostile")))


func _act_enemy(enc: Dictionary, _enemy_id: int, enemy: Dictionary, dt: float) -> void:
	var defenders: Dictionary = enc["defenders"]
	var target_id := _nearest_defender_id(enemy["pos"], defenders)
	if target_id < 0:
		return
	enemy["target_id"] = target_id
	var entry: Dictionary = defenders[target_id]
	var pos: Vector2 = enemy["pos"]
	var target_pos: Vector2 = entry["pos"]
	var dist := pos.distance_to(target_pos)
	var reach := float(enemy.get("reach", 1.0))
	var dir := (target_pos - pos).normalized() if dist > 0.0001 else Vector2(-1, 0)
	if dist > reach:
		var speed := float(enemy.get("speed", 4.5))
		var step := minf(speed * dt, dist - reach)
		pos += dir * step
		enemy["pos"] = pos
		enemy["facing"] = dir
		dist = pos.distance_to(target_pos)
	if dist <= reach + 0.001 and float(enemy.get("cooldown", 0.0)) <= 0.0:
		_enemy_attack(enc, enemy, target_id, entry, dir)


func _enemy_attack(enc: Dictionary, enemy: Dictionary, pid: int, entry: Dictionary, _dir: Vector2) -> void:
	var person: PersonData = society.persons.get(pid)
	if person == null:
		return
	enemy["cooldown"] = float(enemy.get("attack_seconds", 1.4))
	var ranged := bool(enemy.get("ranged", false))
	var defender_skill := combat_skill(pid, CombatRules.SKILL_DEFENCE)
	var formation: StringName = StringName(str(entry.get("formation", "line")))
	var loose := ranged and formation == CombatRules.FORMATION_LOOSE
	var chance := CombatRules.hit_chance(float(enemy.get("skill", 30.0)), defender_skill, policy, loose)
	if training != null:
		training.record_use(pid, CombatRules.SKILL_DEFENCE)
	if rng.randf() > chance:
		return
	var gear: Dictionary = entry["gear"]
	if bool(gear.get("has_shield", false)):
		var facing: Vector2 = entry.get("facing", Vector2(1, 0))
		var to_attacker := ((enemy["pos"] as Vector2) - (entry["pos"] as Vector2)).normalized()
		if facing.dot(to_attacker) >= 0.0:
			var block := float(gear.get("missile_block" if ranged else "block", 0.0))
			var shield_wall := formation == CombatRules.FORMATION_SHIELD_WALL
			var block_chance := CombatRules.block_chance(block, defender_skill, policy, shield_wall)
			if rng.randf() < block_chance:
				_event(enc, "%s blocks with the shield" % person.name)
				return
	var dmg := CombatRules.damage(float(enemy.get("damage", 10.0)), 50.0, 1.0, 1.0,
		float(gear.get("protection", 0.0)), person.attr("resilience"), policy, false, 1.0)
	person.health = maxf(0.0, person.health - dmg)
	entry["damage_taken"] = float(entry.get("damage_taken", 0.0)) + dmg
	if person.health <= 0.0:
		entry["down"] = true
		_event(enc, "%s falls" % person.name)
		society.record_chronicle(pid, "battle", "%s fell in battle" % person.name)
		var defenders: Dictionary = enc["defenders"]
		for other_id in _sorted_keys(defenders):
			if other_id == pid:
				continue
			var other: Dictionary = defenders[other_id]
			if bool(other.get("down", false)) or bool(other.get("fled", false)) or bool(other.get("left", false)):
				continue
			if (other["pos"] as Vector2).distance_to(entry["pos"]) <= policy.ally_fall_radius:
				other["morale"] = clampf(float(other.get("morale", 0.0)) + policy.morale_ally_falls, 0.0, 100.0)
				other["flags"]["ally_fell"] = true


func _nearest_enemy_id(pos: Vector2, enemies: Dictionary) -> int:
	var best := -1
	var best_distance := INF
	for eid in _sorted_keys(enemies):
		var enemy: Dictionary = enemies[eid]
		if bool(enemy.get("down", false)) or bool(enemy.get("fled", false)):
			continue
		var distance := pos.distance_to(enemy["pos"])
		if distance < best_distance:
			best_distance = distance
			best = eid
	return best


func _nearest_defender_id(pos: Vector2, defenders: Dictionary) -> int:
	var best := -1
	var best_distance := INF
	for pid in _sorted_keys(defenders):
		var entry: Dictionary = defenders[pid]
		if bool(entry.get("down", false)) or bool(entry.get("fled", false)) or bool(entry.get("left", false)):
			continue
		var person: PersonData = society.persons.get(pid)
		if person == null or not person.alive or person.departed:
			continue
		var distance := pos.distance_to(entry["pos"])
		if distance < best_distance:
			best_distance = distance
			best = pid
	return best


func _finish_encounter(enc: Dictionary, outcome: String) -> void:
	if not bool(enc.get("active", false)):
		return
	enc["active"] = false
	enc["resolved"] = true
	enc["outcome"] = outcome
	var defenders: Dictionary = enc["defenders"]
	var fallen := 0
	var dead := 0
	var wounded := 0
	var scars := 0
	for pid in _sorted_keys(defenders):
		var entry: Dictionary = defenders[pid]
		var person: PersonData = society.persons.get(pid)
		if person == null or not person.alive or person.departed:
			continue
		if not bool(entry.get("down", false)):
			continue
		fallen += 1
		var gear: Dictionary = entry["gear"]
		var chance := CombatRules.death_chance(society.has_healer,
			bool(gear.get("has_body_armour", false)), policy)
		if rng.randf() < chance:
			dead += 1
			_event(enc, "%s dies of their wounds" % person.name)
			society.record_chronicle(-1, "battle", "%s died of wounds after the fight." % person.name)
			society._kill_person(person, {})
			mobilised.erase(pid)
		else:
			wounded += 1
			person.health = policy.survivor_health
			person.wounded = true
			society.record_chronicle(pid, "battle", "%s survived the fight, wounded" % person.name)
			if rng.randf() < policy.scar_chance:
				scars += 1
				var attrs: Array[String] = ["strength", "speed", "resilience"]
				var pick: String = attrs[rng.randi_range(0, attrs.size() - 1)]
				person.attributes[pick] = maxi(0, int(person.attr(pick)) - roundi(policy.scar_attribute_penalty))
				_add_discipline(person, policy.scar_discipline_bonus)
				person.scars += 1
				society.record_chronicle(pid, "battle", "%s keeps a scar from the fight" % person.name)
	for pid in _sorted_keys(defenders):
		var m: Dictionary = mobilised.get(pid, {})
		if not m.is_empty() and not bool(m.get("home_defence", false)):
			m["phase"] = "rally"
			var person: PersonData = society.persons.get(pid)
			if person != null and not person.command.is_empty() \
					and str(person.command.get("type", "")) == "to_arms":
				person.command["phase"] = "rally"
	var record := {
		"season": society.treasury.season_label, "kind": str(enc.get("kind", "raid")),
		"outcome": outcome, "defenders": defenders.size(),
		"enemies": (enc["enemies"] as Dictionary).size(), "fallen": fallen, "dead": dead,
		"wounded": wounded, "scars": scars, "duration": float(enc.get("elapsed", 0.0)),
		"defending_home": bool(enc.get("defending_home", true)),
	}
	records.append(record)
	while records.size() > MAX_RECORDS:
		records.remove_at(0)
	society.record_chronicle(-1, "battle", "The fight ended: %s (%d fallen, %d dead, %d wounded)." % [
		outcome, fallen, dead, wounded])
	if active_encounter_id == int(enc["id"]):
		active_encounter_id = -1
	encounter_ended.emit(int(enc["id"]), outcome)


func _add_discipline(person: PersonData, amount: float) -> void:
	var value := clampf(float(person.combat_skills.get(CombatRules.SKILL_DISCIPLINE, 0.0)) + amount, 0.0, 100.0)
	person.combat_skills[CombatRules.SKILL_DISCIPLINE] = value
	var peak_key := CombatRules.SKILL_DISCIPLINE
	person.combat_skill_peaks[peak_key] = maxf(float(person.combat_skill_peaks.get(peak_key, 0.0)), value)
	if military != null:
		var profile := military.active_profile(person.id)
		if profile != null:
			profile.military["discipline"] = clampf(profile.military_attr("discipline") + amount, 0.0, 100.0)
			profile.combat_skills[peak_key] = value


func _event(enc: Dictionary, text: String) -> void:
	var events: Array = enc["events"]
	events.append({"t": float(enc.get("elapsed", 0.0)), "text": text})
	while events.size() > MAX_EVENTS:
		events.remove_at(0)


# ------------------------------------------------------------------ squads, orders, stances, formations (§5.8)

func squad_of(person_id: int) -> Dictionary:
	for squad_id in squads:
		var squad: Dictionary = squads[squad_id]
		for member_id in squad["member_ids"]:
			if int(member_id) == person_id:
				return squad
	return {}


func create_squad(person_ids: Array) -> Dictionary:
	## Squads hold 4-12 people; the member with the best leadership commands.
	var members: Array = []
	for raw_id in person_ids:
		var pid := int(raw_id)
		if members.has(pid):
			continue
		var person: PersonData = society.persons.get(pid) if society != null else null
		if person == null or not person.alive or person.departed or person.age < policy.fight_min_age:
			continue
		if not squad_of(pid).is_empty():
			return {"ok": false, "reason": "already_in_squad", "squad_id": -1, "leader_id": -1}
		members.append(pid)
	members.sort()
	if members.size() < CombatRules.SQUAD_MIN or members.size() > CombatRules.SQUAD_MAX:
		return {"ok": false, "reason": "size", "squad_id": -1, "leader_id": -1}
	var leader_id := int(members[0])
	var best := -1.0
	for pid in members:
		var score := _leadership(society.persons[pid])
		if score > best + 0.0001:
			best = score
			leader_id = pid
	var squad := {"id": next_squad_id, "member_ids": members, "leader_id": leader_id,
		"formation": CombatRules.FORMATION_LINE, "order": CombatRules.ORDER_ATTACK,
		"stance": CombatRules.STANCE_AGGRESSIVE}
	squads[next_squad_id] = squad
	next_squad_id += 1
	_apply_squad_to_encounter(squad)
	return {"ok": true, "reason": "", "squad_id": int(squad["id"]), "leader_id": leader_id}


func disband_squad(squad_id: int) -> bool:
	if not squads.has(squad_id):
		return false
	squads.erase(squad_id)
	return true


func set_squad_formation(squad_id: int, formation: StringName) -> bool:
	if not squads.has(squad_id) or not CombatRules.FORMATIONS.has(formation):
		return false
	var squad: Dictionary = squads[squad_id]
	squad["formation"] = formation
	_apply_squad_to_encounter(squad)
	return true


func set_squad_order(squad_id: int, order: StringName) -> bool:
	if not squads.has(squad_id) or not CombatRules.ORDERS.has(order):
		return false
	var squad: Dictionary = squads[squad_id]
	if order == CombatRules.ORDER_STAND_DOWN:
		stand_down_arms(squad["member_ids"])
		return true
	squad["order"] = order
	_apply_squad_to_encounter(squad)
	return true


func set_squad_stance(squad_id: int, stance: StringName) -> bool:
	if not squads.has(squad_id) or not CombatRules.STANCES.has(stance):
		return false
	var squad: Dictionary = squads[squad_id]
	squad["stance"] = stance
	_apply_squad_to_encounter(squad)
	return true


func issue_order(person_id: int, order: StringName) -> bool:
	## Player order during a fight: move, attack, hold, follow, guard, retreat, stand down.
	if not CombatRules.ORDERS.has(order):
		return false
	if order == CombatRules.ORDER_STAND_DOWN:
		stand_down_arms([person_id])
		return true
	var enc := active_encounter()
	if enc.is_empty():
		return false
	var defenders: Dictionary = enc["defenders"]
	if not defenders.has(person_id):
		return false
	var entry: Dictionary = defenders[person_id]
	entry["order"] = order
	if order == CombatRules.ORDER_MOVE or order == CombatRules.ORDER_GUARD:
		entry["order_pos"] = entry["pos"]
	return true


func set_stance(person_id: int, stance: StringName) -> bool:
	if not CombatRules.STANCES.has(stance):
		return false
	var enc := active_encounter()
	if enc.is_empty():
		return false
	var defenders: Dictionary = enc["defenders"]
	if not defenders.has(person_id):
		return false
	(defenders[person_id] as Dictionary)["stance"] = stance
	return true


func _apply_squad_to_encounter(squad: Dictionary) -> void:
	var enc := active_encounter()
	if enc.is_empty():
		return
	var defenders: Dictionary = enc["defenders"]
	for member_id in squad["member_ids"]:
		var pid := int(member_id)
		if not defenders.has(pid):
			continue
		var entry: Dictionary = defenders[pid]
		entry["leader_id"] = int(squad["leader_id"])
		entry["formation"] = squad["formation"]
		if not bool(entry.get("home_defence", false)):
			entry["order"] = squad["order"]
			entry["stance"] = squad["stance"]


# ------------------------------------------------------------------ season hook

func on_season_ended(_season_name: String, _year: int, summary: Dictionary) -> void:
	## Wounded survivors recover over 1-2 seasons (10 health -> 55 -> 100).
	if society == null or policy == null:
		return
	var recovering := 0
	var ids: Array = []
	for pid in society.persons:
		ids.append(int(pid))
	ids.sort()
	for pid in ids:
		var person: PersonData = society.persons[pid]
		if person == null or not person.alive or person.departed or not person.wounded:
			continue
		recovering += 1
		person.health = minf(100.0, person.health + policy.wound_recovery_per_season)
		if person.health >= 100.0 - 0.0001:
			person.wounded = false
	if summary != null:
		summary["wounded_recovering"] = recovering
		summary["militia_mobilised"] = mobilised.size()


func summary() -> Dictionary:
	return {
		"mobilised": mobilised.size(),
		"fighters": mobilised_fighters().size(),
		"home_defence": mobilised_home_defenders().size(),
		"active_encounter": active_encounter_id,
		"squads": squads.size(),
		"records": records.size(),
		"wounded": wounded_count(),
	}


func mobilised_fighters() -> Array:
	var ids: Array = []
	for pid in mobilised:
		if not bool((mobilised[pid] as Dictionary).get("home_defence", false)):
			ids.append(int(pid))
	ids.sort()
	return ids


func mobilised_home_defenders() -> Array:
	var ids: Array = []
	for pid in mobilised:
		if bool((mobilised[pid] as Dictionary).get("home_defence", false)):
			ids.append(int(pid))
	ids.sort()
	return ids


func wounded_count() -> int:
	var count := 0
	if society == null:
		return 0
	for person in society.persons.values():
		if person.alive and not person.departed and person.wounded:
			count += 1
	return count


# ------------------------------------------------------------------ save / load

func _sorted_keys(d: Dictionary) -> Array:
	var keys: Array = []
	for key in d:
		keys.append(int(key))
	keys.sort()
	return keys


func _vec_to_arr(v: Vector2) -> Array:
	return [v.x, v.y]


func _arr_to_vec(raw: Variant) -> Vector2:
	if raw is Array and (raw as Array).size() >= 2:
		return Vector2(float(raw[0]), float(raw[1]))
	return Vector2.ZERO


func _defender_to_dict(entry: Dictionary) -> Dictionary:
	var flags: Dictionary = {}
	var raw_flags: Dictionary = entry.get("flags", {})
	for key in raw_flags:
		flags[str(key)] = bool(raw_flags[key])
	var gear: Dictionary = entry["gear"]
	return {
		"pos": _vec_to_arr(entry["pos"]), "facing": _vec_to_arr(entry.get("facing", Vector2(1, 0))),
		"morale": float(entry.get("morale", 0.0)), "cooldown": float(entry.get("cooldown", 0.0)),
		"target_id": int(entry.get("target_id", -1)), "order": String(entry.get("order", "attack")),
		"stance": String(entry.get("stance", "aggressive")),
		"formation": String(entry.get("formation", "line")),
		"leader_id": int(entry.get("leader_id", -1)),
		"home_defence": bool(entry.get("home_defence", false)),
		"down": bool(entry.get("down", false)), "fled": bool(entry.get("fled", false)),
		"left": bool(entry.get("left", false)), "rally_timer": float(entry.get("rally_timer", 0.0)),
		"ammo": int(entry.get("ammo", 0)), "attacks": int(entry.get("attacks", 0)),
		"hits": int(entry.get("hits", 0)), "damage_dealt": float(entry.get("damage_dealt", 0.0)),
		"damage_taken": float(entry.get("damage_taken", 0.0)),
		"discipline": float(entry.get("discipline", 0.0)), "flags": flags,
		"gear": {
			"weapon_id": String(gear.get("weapon_id", "fists")),
			"shield_id": String(gear.get("shield_id", "")),
			"body_id": String(gear.get("body_id", "")),
			"has_helmet": bool(gear.get("has_helmet", false)),
			"role": String(gear.get("role", "militia")),
			"protection": float(gear.get("protection", 0.0)),
			"block": float(gear.get("block", 0.0)),
			"missile_block": float(gear.get("missile_block", 0.0)),
			"speed_penalty": float(gear.get("speed_penalty", 0.0)),
			"quality": float(gear.get("quality", 1.0)),
			"condition": float(gear.get("condition", 1.0)),
			"has_shield": bool(gear.get("has_shield", false)),
			"has_body_armour": bool(gear.get("has_body_armour", false)),
			"equipped_count": int(gear.get("equipped_count", 0)),
		},
	}


func _defender_from_dict(raw: Dictionary) -> Dictionary:
	var flags: Dictionary = {}
	var raw_flags: Dictionary = raw.get("flags", {})
	for key in raw_flags:
		flags[str(key)] = bool(raw_flags[key])
	var raw_gear: Dictionary = raw.get("gear", {})
	var gear := {
		"weapon_id": StringName(str(raw_gear.get("weapon_id", "fists"))),
		"shield_id": StringName(str(raw_gear.get("shield_id", ""))),
		"body_id": StringName(str(raw_gear.get("body_id", ""))),
		"has_helmet": bool(raw_gear.get("has_helmet", false)),
		"role": StringName(str(raw_gear.get("role", "militia"))),
		"protection": float(raw_gear.get("protection", 0.0)),
		"block": float(raw_gear.get("block", 0.0)),
		"missile_block": float(raw_gear.get("missile_block", 0.0)),
		"speed_penalty": float(raw_gear.get("speed_penalty", 0.0)),
		"quality": float(raw_gear.get("quality", 1.0)),
		"condition": float(raw_gear.get("condition", 1.0)),
		"has_shield": bool(raw_gear.get("has_shield", false)),
		"has_body_armour": bool(raw_gear.get("has_body_armour", false)),
		"equipped_count": int(raw_gear.get("equipped_count", 0)),
	}
	return {
		"pos": _arr_to_vec(raw.get("pos", [0.0, 0.0])),
		"facing": _arr_to_vec(raw.get("facing", [1.0, 0.0])),
		"morale": float(raw.get("morale", 0.0)), "cooldown": float(raw.get("cooldown", 0.0)),
		"target_id": int(raw.get("target_id", -1)),
		"order": StringName(str(raw.get("order", "attack"))),
		"stance": StringName(str(raw.get("stance", "aggressive"))),
		"formation": StringName(str(raw.get("formation", "line"))),
		"leader_id": int(raw.get("leader_id", -1)),
		"home_defence": bool(raw.get("home_defence", false)),
		"down": bool(raw.get("down", false)), "fled": bool(raw.get("fled", false)),
		"left": bool(raw.get("left", false)), "rally_timer": float(raw.get("rally_timer", 0.0)),
		"gear": gear, "ammo": int(raw.get("ammo", 0)), "attacks": int(raw.get("attacks", 0)),
		"hits": int(raw.get("hits", 0)), "damage_dealt": float(raw.get("damage_dealt", 0.0)),
		"damage_taken": float(raw.get("damage_taken", 0.0)),
		"discipline": float(raw.get("discipline", 0.0)), "flags": flags,
	}


func _enemy_to_dict(enemy: Dictionary) -> Dictionary:
	return {
		"kind": str(enemy.get("kind", "bandit")), "name": str(enemy.get("name", "")),
		"pos": _vec_to_arr(enemy["pos"]), "facing": _vec_to_arr(enemy.get("facing", Vector2(-1, 0))),
		"health": float(enemy.get("health", 0.0)), "max_health": float(enemy.get("max_health", 0.0)),
		"damage": float(enemy.get("damage", 10.0)), "reach": float(enemy.get("reach", 1.0)),
		"attack_seconds": float(enemy.get("attack_seconds", 1.4)),
		"skill": float(enemy.get("skill", 30.0)), "resilience": float(enemy.get("resilience", 30.0)),
		"speed": float(enemy.get("speed", 4.5)), "morale": float(enemy.get("morale", 60.0)),
		"armour": float(enemy.get("armour", 0.0)), "ranged": bool(enemy.get("ranged", false)),
		"cooldown": float(enemy.get("cooldown", 0.0)), "target_id": int(enemy.get("target_id", -1)),
		"down": bool(enemy.get("down", false)), "fled": bool(enemy.get("fled", false)),
	}


func _enemy_from_dict(raw: Dictionary) -> Dictionary:
	return {
		"kind": str(raw.get("kind", "bandit")), "name": str(raw.get("name", "")),
		"pos": _arr_to_vec(raw.get("pos", [0.0, 0.0])),
		"facing": _arr_to_vec(raw.get("facing", [-1.0, 0.0])),
		"health": float(raw.get("health", 0.0)), "max_health": float(raw.get("max_health", 0.0)),
		"damage": float(raw.get("damage", 10.0)), "reach": float(raw.get("reach", 1.0)),
		"attack_seconds": float(raw.get("attack_seconds", 1.4)),
		"skill": float(raw.get("skill", 30.0)), "resilience": float(raw.get("resilience", 30.0)),
		"speed": float(raw.get("speed", 4.5)), "morale": float(raw.get("morale", 60.0)),
		"armour": float(raw.get("armour", 0.0)), "ranged": bool(raw.get("ranged", false)),
		"cooldown": float(raw.get("cooldown", 0.0)), "target_id": int(raw.get("target_id", -1)),
		"down": bool(raw.get("down", false)), "fled": bool(raw.get("fled", false)),
	}


func to_dict() -> Dictionary:
	var mob: Dictionary = {}
	for pid in mobilised:
		var entry: Dictionary = mobilised[pid]
		mob[str(pid)] = {
			"role": String(entry.get("role", "militia")), "phase": str(entry.get("phase", "rally")),
			"home_defence": bool(entry.get("home_defence", false)),
			"muster_remaining": float(entry.get("muster_remaining", 0.0)),
			"fetched": int(entry.get("fetched", 0)),
			"professional": bool(entry.get("professional", false)),
		}
	var enc_list: Array = []
	for encounter_id in _sorted_keys(encounters):
		var enc: Dictionary = encounters[encounter_id]
		var defender_map: Dictionary = {}
		for pid in _sorted_keys(enc["defenders"]):
			defender_map[str(pid)] = _defender_to_dict(enc["defenders"][pid])
		var enemy_map: Dictionary = {}
		for eid in _sorted_keys(enc["enemies"]):
			enemy_map[str(eid)] = _enemy_to_dict(enc["enemies"][eid])
		enc_list.append({
			"id": int(enc["id"]), "kind": str(enc.get("kind", "raid")),
			"started": str(enc.get("started", "")), "elapsed": float(enc.get("elapsed", 0.0)),
			"tick": int(enc.get("tick", 0)), "active": bool(enc.get("active", false)),
			"resolved": bool(enc.get("resolved", false)), "outcome": str(enc.get("outcome", "")),
			"defending_home": bool(enc.get("defending_home", true)),
			"next_enemy_id": int(enc.get("next_enemy_id", ENEMY_ID_BASE)),
			"defenders": defender_map, "enemies": enemy_map,
			"events": (enc.get("events", []) as Array).duplicate(true),
		})
	var squad_map: Dictionary = {}
	for squad_id in _sorted_keys(squads):
		var squad: Dictionary = squads[squad_id]
		var members: Array = []
		for member_id in squad["member_ids"]:
			members.append(int(member_id))
		squad_map[str(squad_id)] = {
			"id": int(squad["id"]), "member_ids": members,
			"leader_id": int(squad["leader_id"]), "formation": String(squad.get("formation", "line")),
			"order": String(squad.get("order", "attack")), "stance": String(squad.get("stance", "aggressive")),
		}
	return {
		"rng_state": str(rng.state), "mobilised": mob, "encounters": enc_list,
		"active_encounter_id": active_encounter_id, "next_encounter_id": next_encounter_id,
		"squads": squad_map, "next_squad_id": next_squad_id,
		"records": records.duplicate(true), "accum": _accum,
	}


func from_dict(data: Dictionary) -> void:
	if policy == null or weapons.is_empty():
		_load_catalog()
	mobilised.clear()
	var raw_mob: Dictionary = data.get("mobilised", {})
	for key in raw_mob:
		var raw: Dictionary = raw_mob[key]
		mobilised[int(key)] = {
			"role": StringName(str(raw.get("role", "militia"))),
			"phase": str(raw.get("phase", "rally")),
			"home_defence": bool(raw.get("home_defence", false)),
			"muster_remaining": float(raw.get("muster_remaining", 0.0)),
			"fetched": int(raw.get("fetched", 0)),
			"professional": bool(raw.get("professional", false)),
		}
	encounters.clear()
	for raw_enc in data.get("encounters", []):
		var enc := {
			"id": int(raw_enc.get("id", 0)), "kind": str(raw_enc.get("kind", "raid")),
			"started": str(raw_enc.get("started", "")), "elapsed": float(raw_enc.get("elapsed", 0.0)),
			"tick": int(raw_enc.get("tick", 0)), "active": bool(raw_enc.get("active", false)),
			"resolved": bool(raw_enc.get("resolved", false)),
			"outcome": str(raw_enc.get("outcome", "")),
			"defending_home": bool(raw_enc.get("defending_home", true)),
			"next_enemy_id": int(raw_enc.get("next_enemy_id", ENEMY_ID_BASE)),
			"defenders": {}, "enemies": {}, "events": [],
		}
		var raw_def: Dictionary = raw_enc.get("defenders", {})
		for key in raw_def:
			enc["defenders"][int(key)] = _defender_from_dict(raw_def[key])
		var raw_en: Dictionary = raw_enc.get("enemies", {})
		for key in raw_en:
			enc["enemies"][int(key)] = _enemy_from_dict(raw_en[key])
		for raw_event in raw_enc.get("events", []):
			enc["events"].append({"t": float(raw_event.get("t", 0.0)), "text": str(raw_event.get("text", ""))})
		encounters[int(enc["id"])] = enc
	active_encounter_id = int(data.get("active_encounter_id", -1))
	next_encounter_id = int(data.get("next_encounter_id", 1))
	squads.clear()
	var raw_squads: Dictionary = data.get("squads", {})
	for key in raw_squads:
		var raw_squad: Dictionary = raw_squads[key]
		var members: Array = []
		for member_id in raw_squad.get("member_ids", []):
			members.append(int(member_id))
		squads[int(key)] = {
			"id": int(raw_squad.get("id", int(key))), "member_ids": members,
			"leader_id": int(raw_squad.get("leader_id", -1)),
			"formation": StringName(str(raw_squad.get("formation", "line"))),
			"order": StringName(str(raw_squad.get("order", "attack"))),
			"stance": StringName(str(raw_squad.get("stance", "aggressive"))),
		}
	next_squad_id = int(data.get("next_squad_id", 1))
	records.clear()
	for raw_record in data.get("records", []):
		records.append((raw_record as Dictionary).duplicate(true))
	_accum = float(data.get("accum", 0.0))
	var saved_state := int(str(data.get("rng_state", "0")))
	if saved_state != 0:
		rng.state = saved_state
