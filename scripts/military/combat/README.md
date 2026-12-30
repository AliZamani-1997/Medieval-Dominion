# scripts/military/combat

Character Behaviour System §5-§6 (S11): call to arms, combat, squads and guard-building training.

## Contents

- `combat_policy.gd` — `CombatPolicy` (`Resource`): call-to-arms ages/health, gear fetch time, hit/block/damage/move formulas, morale events, death/scar/wound numbers, formation modifiers, tick and field distances, hostile profiles (wolf, boar, bandit, bandit archer).
- `weapon_profile.gd` — `WeaponProfile` (`Resource`): one row of the §5.4 weapon table (damage, reach/range, seconds per attack, clip, ammo, two-handed, armour pierce, shield-block multiplier, charge multiplier, mapped equipment/tool ids).
- `shield_profile.gd` — `ShieldProfile` (`Resource`): block chance, missile block, speed penalty.
- `armor_profile.gd` — `ArmorProfile` (`Resource`): protection, speed penalty, slot (BODY or HEAD).
- `combat_rules.gd` — `CombatRules`: pure static formulas and tables (roles from carried items, hit chance, block chance, protection cap, damage, move speed, starting morale, death chance, course gain; orders, stances, formations, skill ids).
- `combat_manager.gd` — `CombatManager` (`Node`): `gear_for()` / `role_of()` from carried items; `call_to_arms()` / `stand_down_arms()` (militia mobilisation, armoury gear fetch, home defence, sheltering); mustering timers; encounters (`start_encounter`, `advance`, `end_encounter`) with fixed-tick movement, attacks, shield blocks, morale events, fleeing and rallying, down / wound / death / scar resolution; squads (`create_squad`, formation/order/stance), per-person `issue_order` / `set_stance`; season wound recovery; `to_dict` / `from_dict`.
- `training_course.gd` — `TrainingCourse` (`Resource`): course id, skill id, description, Conditioning attribute choice.
- `guard_building.gd` — `GuardBuilding` (`Resource`): level, places, skill cap, cost per trainee per season.
- `training_manager.gd` — `TrainingManager` (`Node`): guard building levels, course enrolment (age, places, cost paid to the trader), season gains `20 × (0.5 + intellect/100) × (1 − skill/cap)` capped by the building, instructor rule above skill 30, unused-skill decay after 4 idle seasons (never below half peak), optional drill day (+3 skill, −0.2 work share for militia), trainee work factor 0.5, `to_dict` / `from_dict`.

## Conventions

- Rules: `docs/rules/Medieval_Dominion_Character_Behaviour_System.md` §5-§6 (skill `medieval-rule-character-behavior-system`) and the Soldier System rules for service profiles (skill `medieval-rule-soldier-system`).
- Combat never creates goods, money or people: it works on existing `PersonData`, `MilitaryManager` profiles and `EquipmentManager` items. Damage lowers the person's normal `health`; death goes through `PopulationManager._kill_person()` so family, inheritance and gear follow the Society rules.
- Every action has a readable reason (`BehaviourManager._command_activity()` handles the `to_arms` order: muster, rally, fight, defend home).
- Deterministic: `CombatManager` has its own RNG (seed × 5231 + 17), saved in the game save; the encounter tick is 0.25 s and iterates ids in sorted order.
- Existing equipment mapping: `weapon_sword` → sword, `weapon_spear` → spear, `weapon_bow` → bow, `weapon_club` → axe row (crude one-handed striking weapon), `shield_wooden` → round shield row, `armor_gambeson` → gambeson, `armor_mail` → chainmail, `helmet_iron` → helmet, `helmet_kettle` → kettle hat (own `kettle_hat` profile: 0.09 protection, 0.01 speed penalty), work tools → work tool row. Weapons/shields/armour without equipment definitions yet (dagger, mace, flail, halberd, greatsword, javelin, crossbow, buckler/heater/kite/tower, leather/brigandine/scale/plate) exist as catalog data for future equipment.
- §11 age curve / §12 growth table are not applied (owner decision pending); Conditioning gives +1 to the better of strength or speed only.
