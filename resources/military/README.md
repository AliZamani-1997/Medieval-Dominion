# resources/military

Static soldier data (Soldier System §25).

## Contents

- `service_policy.tres` — `ServicePolicy`: wages, rank multipliers, militia compensation/work factor, eligibility, morale/fatigue/progression constants, promotion thresholds.
- `skills/` — 7 `SkillDefinition` resources. See [skills/README.md](skills/README.md).
- `roles/` — 6 `SoldierRoleDefinition` resources. See [roles/README.md](roles/README.md).
- `training/` — 6 `TrainingProgram` resources. See [training/README.md](training/README.md).
- `combat/` — S11 Character Behaviour System §5-§6 data: `combat_policy.tres`, 13 `WeaponProfile`, 5 `ShieldProfile`, 8 `ArmorProfile` (6 body + helmet + kettle hat), 7 `TrainingCourse` and 3 `GuardBuilding` resources. See [combat/README.md](combat/README.md).

## Conventions

- Money amounts are in hundredths of a coin; durations are simulation seconds; skill XP for the next level is `base_xp + xp_growth * level`.
