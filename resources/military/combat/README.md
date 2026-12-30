# resources/military/combat

Static data for the Character Behaviour System §5-§6 (S11): call to arms, combat and guard training.

## Contents

- `combat_policy.tres` — `CombatPolicy`: call-to-arms eligibility (18–54 fight, health ≥ 40, 55+ defend home, keep-one-parent-home), gear fetch time (2 s + 1.5 s per piece, max 8 s), hit/block/damage/move formulas, morale events and flee/rally thresholds, death chance and scar rules, wound recovery, formation modifiers, tick/field constants and hostile profiles (`wolf`, `boar`, `bandit`, `bandit_archer`).
- `weapons/` — 13 `WeaponProfile` resources matching the §5.4 weapon table: fists, work_tool, dagger, sword, axe, mace, flail, spear, halberd, greatsword, javelin, bow, crossbow. Each lists the equipment definition or tool ids that count as that weapon when carried.
- `shields/` — 5 `ShieldProfile` resources: buckler, round (mapped from `shield_wooden`), heater, kite, tower.
- `armor/` — 7 `ArmorProfile` resources: gambeson (`armor_gambeson`), leather, brigandine, chainmail (`armor_mail`), scale, plate and the helmet (+8% protection, +1% penalty).
- `courses/` — 7 `TrainingCourse` resources: melee, archery, defence, conditioning, discipline, leadership, field_care.
- `guard_buildings/` — 3 `GuardBuilding` resources: L1 watch platform (2 places, cap 30, 10 coins), L2 watchtower (4, 60, 20), L3 keep (8, 90, 30).

## Conventions

- All numbers are starting values; change balance here, not in code.
- Money amounts are in hundredths of a coin; distances in metres; durations in simulation seconds.
