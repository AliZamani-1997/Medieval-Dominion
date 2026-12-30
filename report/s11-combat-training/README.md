# Character Behaviour System — call to arms, combat and military training (S11)

**Date:** 2026-12-30
**Status:** Completed — Character Behaviour System §5 (call to arms, items, combat, squads) and §6 (military training) implemented and tested
**Rule:** `docs/rules/Medieval_Dominion_Character_Behaviour_System.md` §5, §6, §9 (saving), §10 build-order row S11
**Reported as:** `Stage: S11 — call to arms, items, combat, training, squads (Character Behaviour System §5-§6)`

## Requested

Resume the unfinished work. The behaviour core (§2-§4, §7) was committed; the open continuation of the same rule is the S11 row: call to arms, items deciding the fighting role, combat formulas, morale, falling/wounds/death, orders/stances/squads/formations and training at the guard buildings. §11 age curve / §12 growth table remain an owner decision (balance-changing) and were not applied.

## Done

- **Data resources** (`resources/military/combat/`):
  - `combat_policy.tres` (`CombatPolicy`): call-to-arms ages/health, keep-one-parent-home policy, gear fetch time (2 s + 1.5 s per piece, max 8 s), hit/block/damage/move constants, morale events and flee/rally thresholds, death/scar/wound numbers, formation modifiers, tick/field distances and hostile profiles (wolf, boar, bandit, bandit archer).
  - 13 `WeaponProfile` resources matching the §5.4 weapon table (fists 5, work tool 10, dagger 10, sword 18, axe 20, mace 17 with 30% armour pierce, flail 19 halving shield block, spear 16 ×1.5 vs charging animals, halberd 24 two-handed, greatsword 28 two-handed, javelin 20 ×3, bow 14 ×20 arrows, crossbow 24 with 30% armour pierce ×16 bolts), 5 `ShieldProfile` (buckler 15/0, round 25/3, heater 28/3, kite 35/6, tower 45/12 with 65% vs missiles), 7 `ArmorProfile` (gambeson 15/2, leather 20/3, brigandine 35/7, chainmail 40/10, scale 45/12, plate 55/16, helmet +8/+1, cap 65%), 7 `TrainingCourse` (Melee, Archery, Defence, Conditioning, Discipline, Leadership, Field care) and 3 `GuardBuilding` (L1 watch platform 2 places/cap 30/10 coins, L2 watchtower 4/60/20, L3 keep 8/90/30).
  - Existing equipment mapping: `weapon_sword`→sword, `weapon_spear`→spear, `weapon_bow`→bow, `weapon_club`→axe row (crude one-handed striking weapon), `shield_wooden`→round shield row, `armor_gambeson`→gambeson, `armor_mail`→chainmail, `helmet_iron`→helmet, work tools (`tool_*`)→work tool row. Weapons/shields/armour without equipment definitions yet exist as catalog data for future equipment (no new equipment definitions were added, so the 9 definitions / 9 recipes invariant of M04 stays intact).
- **`CombatRules`** (`scripts/military/combat/combat_rules.gd`): pure formulas and tables — `role_for(weapon, has_shield)` (bow/crossbow→Archer, javelin→Skirmisher, spear/halberd→Spearman, one-handed weapon + shield→Shield fighter, greatsword or one-handed without shield→Assault fighter, tool/nothing→Militia), `hit_chance` (0.65 + (att−def)/200, 0.15..0.95; loose formation ×0.75 for missiles), `block_chance` (shield × (0.5 + Defence/200), front only; shield wall +15%), `total_protection` (capped 65%), `effective_protection` (mace/crossbow ignore 30%), `damage` (weapon × (0.7 + strength/167) × quality × condition × (1 − protection) × (1 − resilience/500); spear ×1.5 vs charging animals), `move_speed` (base × (0.8 + speed/250) × (1 − penalties); shield wall ×0.6), `starting_morale` (40 + 0.3 spirit + 0.2 discipline), `death_chance` (35% − 20 healer − 10 body armour, floor 5%), `course_gain` (20 × (0.5 + intellect/100) × (1 − skill/cap)).
- **`CombatManager`** (`scripts/military/combat/combat_manager.gd`):
  - `gear_for(person_id)` / `role_of(person_id)`: resolves carried items right now (hand weapon from the loadout, work tool, fists; shield; body armour; helmet) into role, protection, block, speed penalty, quality/condition — changing items changes role and values.
  - `call_to_arms(person_ids)`: adults 18–54 with health ≥ 40 fight (militia mobilisation through `MilitaryManager.mobilize_militia`, existing profile kept for militia/professionals); adults 55+ defend near home without a militia profile; children/youth under 18, pregnant, wounded, health < 40 shelter with a recorded reason; optional `keep_one_parent_home` policy; unarmed fighters fetch armoury gear into empty slots only (government instances) and muster for 2–8 s; private or in-hand items stay; `BehaviourManager` gets a `to_arms` Command order with readable reasons ("fetching gear from the armoury", "rallying at the rally point (Spearman)", "Fighting: Spearman", "defending near home").
  - `stand_down_arms(person_ids)`: order cleared, previous mode restored, militia demobilised (government gear returns to the armoury, compensation settled once through the existing Soldier System ledger), fighters resume their job; ten call/stand-down cycles duplicate no person and no item.
  - Encounters (`start_encounter`, `advance`, `end_encounter`): fixed 0.25 s tick, positions in metres, nearest-target movement and attacks, ranged ammo (archers switch to fists when out), front-only shield block with shield-wall bonus, spear charge bonus, morale events (outnumbered 2:1 −15, own health < 40 −10, ally falls nearby −10, leader within 10 m +10, defending home +15), fleeing below 25, rally after 10 s near a leader, enemy morale and fleeing. `defending_home` gives +15 at the start.
  - Falling/wounds/death: health 0 = down; after the fight death chance 35% − 20 with a healer − 10 with body armour (floor 5%); survivors return with 10 health and the `wounded` flag, recover 45 per season (two seasons), 20% keep a scar (−5 one physical attribute, +5 discipline on the profile and in the combat record); death goes through `PopulationManager._kill_person()` so family, inheritance, gear and the service profile follow the Society rules. Felling a wolf earns the name `Wolfslayer`; battles are written to the person and village chronicle; fight records are kept (latest 100).
  - Squads (4–12, the best leader commands), formations (line, shield wall, loose), orders (move, attack, hold, follow, guard, retreat, stand down) and stances (aggressive, defensive, hold ground, avoid) for individuals and squads.
  - Wound recovery in `on_season_ended()`; full `to_dict` / `from_dict` of mobilisation, squads, records and a fight in progress (positions, orders, stances, formations, morale, cooldowns, ammo, enemy state, RNG).
- **`TrainingManager`** (`scripts/military/combat/training_manager.gd`): guard building levels (`set_guard_level(1..3)`), enrolment (adults only, one course per trainee per season, places limit, cost per trainee paid treasury → trader, ledger `guard_training`), season gains with the building cap (30/60/90), instructor rule (training above skill 30 needs another adult with a higher skill; otherwise blocked and recorded), unused-skill decay (after 4 idle seasons −2 per season, never below half the peak; combat use or training keeps a skill fresh), optional drill day (all militia +3 to their best melee/archery/defence skill, ×0.8 work share), trainee keeps half work share (`work_factor` multiplied into production), Conditioning +1 to the better of strength/speed, save/load.
- **Integration**: `PersonData` combat fields (`combat_skills`, `combat_skill_idle`, `combat_skill_peaks`, `wounded`, `scars`) saved/loaded; `PopulationManager.attach_combat()` / `attach_training()`, training work factor in production, wound recovery and training hooks in `process_season`; `BehaviourManager._command_activity()` `to_arms` order; `SoldierServiceProfile.combat_skills` mirrored on profile creation/save/load; `ServicePolicy.militia_max_age` 50 → 54 to match §5.1; `main.gd` creates and advances both managers, saves/loads them, and the alarm bell (`B`) also calls the militia to arms; `MilitaryPanel` gains a To arms / Stand down row and a guard-training chip (trainees / places).
- **Tests**: `tests/test_s11_combat_training.gd` (317 checks) registered in `tests/run_all.gd`.
- **Screenshot**: `screenshots/s11_to_arms.png` — military panel with To arms / Stand down, training chip 1/2, eight militia rows and the toast "To arms! 8 answered the call, 0 defending home." (`capture_screenshot.gd` flag `toarms`).
- **Docs kept current:** `docs/PROGRESS.md` (owner-approved progress file), folder READMEs (`scripts/military/combat/`, `resources/military/combat/`, `scripts/military/`, `scripts/`, `resources/military/`, `resources/`, `tests/`, `report/`, `screenshots/`, `tools/`), rule skill repository status, project memory.

## Verification

- **All 19 suites pass** (`tests/run_all.gd`): **2906 checks, 0 failures** — previous 18 suites unchanged (2589 checks) plus `test_s11_combat_training` 317 checks.
- Main scene and main menu run headless without script errors; screenshot captured with the real renderer and inspected.
- The S11 suite covers the rule's test list:
  - [x] No child, youth or pregnant person (nor wounded or health < 40) can be mobilised; 55+ defend only near home.
  - [x] Call to arms and stand down ten times: no duplicated person or item (8 people, 4 armoury items, 80 archived profiles, no active mapping, all gear back in storage, invariants hold).
  - [x] Changing carried items changes role and combat values (fists/tool/bow/spear/sword+shield/sword alone/gambeson/helmet/mail).
  - [x] Every table value and formula matches the rule document (weapons, shields, armour, hit/block/protection/damage/move/morale/death/course gain).
  - [x] Orders, stances, formations (shield wall 0.6× speed, +15% block), squads (4–12, best leader) and morale events; flee below 25 and rally after 10 s near a leader.
  - [x] Falling, forced death branch (profile closed, Society death settlement), forced survivor branch (10 health, scar −5/+5, two-season recovery).
  - [x] Training never passes the building cap (30 at L1, 90 at L3); instructor rule above 30; costs, places, age limit, trainee half work share, drill day (+3 skill, −0.2 work share for militia), idle decay after 4 seasons to half the peak.
  - [x] Save and load during a fight restores orders, stances, formations, health, morale, positions, mobilisation and squads; the continued fight is identical tick by tick and resolves with the same record.
  - [x] Same seed and orders give the same outcome and survivor health.

## Not verified

- The look and feel of a fight, the To arms / Stand down buttons and the bell toast were checked through one renderer screenshot; a human playtest is still welcome.
- No visual weapon/shield/armour attachment on character models yet (the characters are single GLBs); the fight is simulated in 2D field coordinates and shown through activity states and the panel.
- Balance values (hostile profiles, morale timing, death chance, training cost/gain) are starting values and untested by a human.

## Not implemented yet (rule sections left for later stages)

- §11 age curve / born–earned split and §12 growth table (owner decision; balance-changing). Conditioning gives only +1 to the better of strength or speed for now.
- Character card UI, village panel filters/alerts, armoury panel; friendships/rivalries, heirlooms, veterans' tales, memorial, harvest festival, weather habits; enemy AI beyond nearest-target advance (no bandit tactics or sieges).
- The rule's asset note (separate attachable weapon/shield/armour parts on the character rig) is not done.

## Changed files

- New: `scripts/military/combat/{combat_policy,weapon_profile,shield_profile,armor_profile,combat_rules,combat_manager,training_course,guard_building,training_manager}.gd`, `scripts/military/combat/README.md`, `resources/military/combat/combat_policy.tres`, `resources/military/combat/{weapons,shields,armor,courses,guard_buildings}/*.tres`, `resources/military/combat/README.md`, `tests/test_s11_combat_training.gd`, `report/s11-combat-training/README.md`, `screenshots/s11_to_arms.png`.
- Modified: `scripts/society/person_data.gd`, `scripts/society/population_manager.gd`, `scripts/behaviour/behaviour_manager.gd`, `scripts/military/military_manager.gd`, `scripts/military/soldiers/soldier_service_profile.gd`, `scripts/military/soldiers/service_policy.gd`, `resources/military/service_policy.tres`, `scripts/main.gd`, `scripts/ui/military_panel.gd`, `tools/capture_screenshot.gd`, `tests/run_all.gd`, `tests/README.md`, `scripts/military/README.md`, `scripts/README.md`, `resources/military/README.md`, `resources/README.md`, `report/README.md`, `screenshots/README.md`, `tools/README.md`, `.workbuddy-ai/skills/medieval-rule-character-behavior-system/SKILL.md`, `docs/PROGRESS.md` (owner-approved progress file), project memory.

## Decisions taken (recorded in docs/PROGRESS.md)

- Defender skill for the hit-chance formula is the Defence combat skill (avoiding hits); attacker skill is Melee for hand weapons and Archery for missiles (bow, crossbow, javelin).
- Existing equipment maps onto rule rows without new equipment definitions: `weapon_club` uses the axe row, `shield_wooden` the round shield row, gambeson/mail/helmet their matching rows.
- Combat skills (0..100) live on `PersonData` so any villager can train without a service profile; they are mirrored into `SoldierServiceProfile.combat_skills` while service is active and restored on load.
- Training above skill 30 is blocked (no gain, recorded `no_instructor`) when no other adult has a higher skill in that course; the instructor is any living adult with a higher skill.
- Instructors and trained people lose unused skill through the same decay rule, so an instructor must keep practising to keep teaching above a trainee's level.
- A fight is a small 2D field encounter (metres, 0.25 s tick); the player gives orders through `CombatManager` (the military panel exposes To arms / Stand down; individual orders and squads are API-level for now).

## Decisions I need from the owner

- Whether to adopt §11/§12 (age curve, born/earned split, growth table, full training attribute gains) now — still balance-changing.
- Next stage: S10 industry chains (iron/copper, leather, textiles), S5 200-season gate + S4 buyer order (other families → government → trader), or S12 challenge checklist / S13 terrain and benchmark scenes.
