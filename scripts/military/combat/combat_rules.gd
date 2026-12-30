class_name CombatRules
extends RefCounted
## Pure combat formulas (Character Behaviour System §5.3-§5.8, §6). Stateless: every number
## comes from CombatPolicy or the caller, so the manager, the UI and the tests share one
## definition. Nothing here creates goods, money or people.

# Roles decided by the carried items (§5.3).
const ROLE_MILITIA: StringName = &"militia"
const ROLE_ARCHER: StringName = &"archer"
const ROLE_SKIRMISHER: StringName = &"skirmisher"
const ROLE_SPEARMAN: StringName = &"spearman"
const ROLE_SHIELD_FIGHTER: StringName = &"shield_fighter"
const ROLE_ASSAULT_FIGHTER: StringName = &"assault_fighter"
const ROLE_NAMES: Dictionary = {
	&"militia": "Militia", &"archer": "Archer", &"skirmisher": "Skirmisher",
	&"spearman": "Spearman", &"shield_fighter": "Shield fighter",
	&"assault_fighter": "Assault fighter",
}
const ARCHER_WEAPONS: Array[StringName] = [&"bow", &"crossbow"]
const SKIRMISHER_WEAPONS: Array[StringName] = [&"javelin"]
const SPEAR_WEAPONS: Array[StringName] = [&"spear", &"halberd"]
const ONE_HANDED_WEAPONS: Array[StringName] = [&"dagger", &"sword", &"axe", &"mace", &"flail"]

# Combat skills (0..100) improved by training (§6).
const SKILL_MELEE: StringName = &"melee"
const SKILL_ARCHERY: StringName = &"archery"
const SKILL_DEFENCE: StringName = &"defence"
const SKILL_CONDITIONING: StringName = &"conditioning"
const SKILL_DISCIPLINE: StringName = &"discipline"
const SKILL_LEADERSHIP: StringName = &"leadership"
const SKILL_FIELD_CARE: StringName = &"field_care"
const SKILL_NAMES: Dictionary = {
	&"melee": "Melee", &"archery": "Archery", &"defence": "Defence",
	&"conditioning": "Conditioning", &"discipline": "Discipline",
	&"leadership": "Leadership", &"field_care": "Field care",
}
const SKILL_IDS: Array[StringName] = [
	&"melee", &"archery", &"defence", &"conditioning", &"discipline", &"leadership", &"field_care",
]

# Orders, stances and formations (§5.8).
const ORDER_MOVE: StringName = &"move"
const ORDER_ATTACK: StringName = &"attack"
const ORDER_HOLD: StringName = &"hold"
const ORDER_FOLLOW: StringName = &"follow"
const ORDER_GUARD: StringName = &"guard"
const ORDER_RETREAT: StringName = &"retreat"
const ORDER_STAND_DOWN: StringName = &"stand_down"
const ORDERS: Array[StringName] = [&"move", &"attack", &"hold", &"follow", &"guard", &"retreat", &"stand_down"]
const STANCE_AGGRESSIVE: StringName = &"aggressive"
const STANCE_DEFENSIVE: StringName = &"defensive"
const STANCE_HOLD_GROUND: StringName = &"hold_ground"
const STANCE_AVOID: StringName = &"avoid"
const STANCES: Array[StringName] = [&"aggressive", &"defensive", &"hold_ground", &"avoid"]
const FORMATION_LINE: StringName = &"line"
const FORMATION_SHIELD_WALL: StringName = &"shield_wall"
const FORMATION_LOOSE: StringName = &"loose"
const FORMATIONS: Array[StringName] = [&"line", &"shield_wall", &"loose"]

# Squads (§5.8): 4-12 people, the best leader commands.
const SQUAD_MIN := 4
const SQUAD_MAX := 12
# Animal kinds that count as charging animals for the spear bonus (§5.4).
const CHARGING_ANIMALS: Array[String] = ["wolf", "boar"]


static func role_for(weapon_id: StringName, has_shield: bool) -> StringName:
	## Role follows the carried items, never a permanent class (§5.3).
	if ARCHER_WEAPONS.has(weapon_id):
		return ROLE_ARCHER
	if SKIRMISHER_WEAPONS.has(weapon_id):
		return ROLE_SKIRMISHER
	if SPEAR_WEAPONS.has(weapon_id):
		return ROLE_SPEARMAN
	if weapon_id == &"greatsword":
		return ROLE_ASSAULT_FIGHTER
	if ONE_HANDED_WEAPONS.has(weapon_id):
		return ROLE_SHIELD_FIGHTER if has_shield else ROLE_ASSAULT_FIGHTER
	return ROLE_MILITIA


static func role_name(role_id: StringName) -> String:
	return str(ROLE_NAMES.get(role_id, "Militia"))


static func skill_for_weapon(weapon: WeaponProfile) -> StringName:
	## Archers and other missile users use Archery; everyone else uses Melee (§5.5).
	if weapon != null and weapon.ranged:
		return SKILL_ARCHERY
	return SKILL_MELEE


static func hit_chance(attacker_skill: float, defender_skill: float, policy: CombatPolicy,
		loose: bool = false) -> float:
	## clamp(0.65 + (attacker_skill - defender_skill) / 200, 0.15, 0.95); loose formation
	## reduces missile hits by 25%.
	var base := policy.hit_base + (attacker_skill - defender_skill) / policy.hit_skill_divisor
	var chance := clampf(base, policy.hit_min, policy.hit_max)
	if loose:
		chance *= policy.loose_missile_hit_multiplier
	return clampf(chance, 0.0, 1.0)


static func block_chance(shield_block: float, defence_skill: float, policy: CombatPolicy,
		shield_wall: bool = false) -> float:
	## shield_block x (0.5 + defence_skill / 200), front only; shield wall adds +15% block.
	if shield_block <= 0.0:
		return 0.0
	var chance := shield_block * (policy.block_base_factor + defence_skill / policy.block_skill_divisor)
	if shield_wall:
		chance += policy.shield_wall_block_bonus
	return clampf(chance, 0.0, 1.0)


static func total_protection(body_protection: float, helmet_protection: float,
		policy: CombatPolicy) -> float:
	## Body armour + helmet (+8%), capped at 65%.
	return clampf(body_protection + helmet_protection, 0.0, policy.protection_cap)


static func effective_protection(protection: float, weapon: WeaponProfile) -> float:
	## Mace and crossbow ignore 30% of armour; other weapons use the full protection.
	if weapon == null or weapon.armour_pierce <= 0.0:
		return protection
	return protection * (1.0 - weapon.armour_pierce)


static func damage(weapon_damage: float, strength: float, quality: float, condition: float,
		protection: float, resilience: float, policy: CombatPolicy,
		charging_animal: bool = false, charge_multiplier: float = 1.0) -> float:
	## weapon x (0.7 + strength / 167) x quality x condition x (1 - protection)
	## x (1 - resilience / 500). Spear x1.5 against charging animals.
	var amount := weapon_damage * (policy.damage_strength_base + strength / policy.damage_strength_divisor)
	amount *= quality * condition
	amount *= 1.0 - clampf(protection, 0.0, policy.protection_cap)
	amount *= 1.0 - clampf(resilience, 0.0, 100.0) / policy.damage_resilience_divisor
	if charging_animal and charge_multiplier > 1.0:
		amount *= charge_multiplier
	return maxf(amount, 0.0)


static func move_speed(speed_attr: float, gear_penalty: float, policy: CombatPolicy,
		formation: StringName = FORMATION_LINE) -> float:
	## base x (0.8 + speed / 250) x (1 - gear penalties); shield wall -40% speed.
	var speed := policy.base_walk_speed * (0.8 + speed_attr / 250.0)
	speed *= 1.0 - clampf(gear_penalty, 0.0, 0.9)
	if formation == FORMATION_SHIELD_WALL:
		speed *= policy.shield_wall_speed_multiplier
	return maxf(speed, 0.1)


static func starting_morale(spirit: float, discipline: float, policy: CombatPolicy) -> float:
	## 40 + 0.3 x spirit + 0.2 x discipline.
	return clampf(policy.morale_base + policy.morale_spirit * spirit
		+ policy.morale_discipline * discipline, 0.0, 100.0)


static func death_chance(has_healer: bool, has_body_armour: bool, policy: CombatPolicy) -> float:
	## 35% after a fight; -20 with a healer in the village, -10 with body armour, never below 5%.
	var chance := policy.death_chance_base
	if has_healer:
		chance -= policy.death_chance_healer
	if has_body_armour:
		chance -= policy.death_chance_armour
	return maxf(chance, policy.death_chance_min)


static func course_gain(intellect: float, skill: float, cap: float) -> float:
	## Training gain: 20 x (0.5 + intellect / 100) x (1 - skill / cap) (§6).
	if cap <= 0.0:
		return 0.0
	return 20.0 * (0.5 + intellect / 100.0) * maxf(0.0, 1.0 - skill / cap)
