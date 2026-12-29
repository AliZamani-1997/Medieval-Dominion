# resources/military

Static soldier data (Soldier System §25).

## Contents

- `service_policy.tres` — `ServicePolicy`: wages, rank multipliers, militia compensation/work factor, eligibility, morale/fatigue/progression constants, promotion thresholds.
- `skills/` — 7 `SkillDefinition` resources. See [skills/README.md](skills/README.md).
- `roles/` — 6 `SoldierRoleDefinition` resources. See [roles/README.md](roles/README.md).
- `training/` — 6 `TrainingProgram` resources. See [training/README.md](training/README.md).

## Conventions

- Money amounts are in hundredths of a coin; durations are simulation seconds; skill XP for the next level is `base_xp + xp_growth * level`.
