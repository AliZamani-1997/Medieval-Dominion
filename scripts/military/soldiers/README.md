# scripts/military/soldiers

Soldier System data classes and pure formulas (Soldier System §5–§13, §25).

## Contents

- `soldier_service_profile.gd` — `SoldierServiceProfile` (`RefCounted`): service type/status, dates, rank, role, military attributes, conditions, skills, history, idempotence guards.
- `skill_definition.gd` — `SkillDefinition` (`Resource`): level cap, XP curve, role tags.
- `soldier_role_definition.gd` — `SoldierRoleDefinition` (`Resource`): required skills, readiness, service types, equipment tags, suitability weights.
- `training_program.gd` — `TrainingProgram` (`Resource`): duration, cost, skill targets, fatigue/discipline/experience effects, eligible service types.
- `training_session.gd` — `TrainingSession`: status, elapsed time, cost, applied guard.
- `service_policy.gd` — `ServicePolicy` (`Resource`): wages, rank multipliers, militia compensation/work factor, eligibility, morale/fatigue/progression constants.
- `soldier_rules.gd` — `SoldierRules`: skill progression, readiness evaluation, role eligibility and suitability.
- `soldier_performance_calculator.gd` — `SoldierPerformanceCalculator`: versioned derived performance from person, skills, condition, equipment and role.

## Conventions

- Derived values are recalculated on demand and never stored on the person or profile.
- Military skills are learned data in `profile.skills`; never copied from genetic attributes.
- Profile state is saved inside `MilitaryManager.to_dict()`; definitions live in `res://resources/military/`.
