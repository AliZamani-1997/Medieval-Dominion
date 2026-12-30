# scripts/military

Military systems (M04): Soldier System service profiles and the Military Equipment System.

## Contents

- `military_manager.gd` — `MilitaryManager` (`Node`): profiles attached to existing Society persons, professional recruitment, militia mobilization, lifecycle transitions, leave, promotion, roles, training, morale/fatigue/readiness, wages/compensation, season and death hooks, equipment bridge, save/load.
- `equipment/` — definitions, instances, loadouts, templates, production, durability, repair, recovery, salvage. See [equipment/README.md](equipment/README.md).
- `soldiers/` — service profile, skill/role/training/policy resources, pure formulas. See [soldiers/README.md](soldiers/README.md).
- `combat/` — Character Behaviour System §5-§6 (S11): `CombatManager` (call to arms, carried items → role, encounters, morale, wounds, squads, orders/stances/formations), `TrainingManager` (guard building courses, caps, instructor rule, decay, drill day), `CombatRules` and the combat data resources. See [combat/README.md](combat/README.md).

## Conventions

- Rules: `docs/rules/Medieval_Dominion_Soldier_System.md`, `docs/rules/Medieval_Dominion_Military_Equipment_Production_System.md`, `docs/rules/Medieval_Dominion_Character_Behaviour_System.md` §5-§6; enforced by the `medieval-rule-soldier-system`, `medieval-rule-military-equipment-production` and `medieval-rule-character-behavior-system` skills.
- A soldier is always an existing Society person (`person_id`); never create a second person record. Family, household, occupation, money and equipment stay authoritative in their own systems.
- Runtime state is `RefCounted`/plain dictionaries saved with `to_dict` / `from_dict`; definitions are `.tres` Resources in `res://resources/military/` and `res://resources/equipment/`.
- Unit membership and command (`unit_id`, `commander_person_id`) are references only; the future Military Unit System owns them.
