# scripts/society

Society and family simulation (M01 + M02: people, households, jobs, seasons, family, inheritance).

## Contents

- `person_data.gd` — `PersonData` (`RefCounted`): identity, sex, age, attributes (0–100), skills, job, household, family id, parents/partner, alive/departed flags.
- `household_data.gd` — `HouseholdData`: members, stock (food, wood, stone), satisfaction, house level/capacity, orphan guardian, low-mood counter.
- `job_definition.gd` — `JobDefinition` (`Resource`): weights, base output, product, state resource, wage.
- `society_rules.gd` — `SocietyRules`: inheritance, age factor, aptitude, job output formula, fit stars.
- `population_manager.gd` — `PopulationManager` (`Node`): founds four couples, job assignment, season settlement (production, consumption, reserves, sales/tax/fees, wages, loans, satisfaction, skills), aging, conceptions/births, deaths, equal inheritance, orphan guardianship, newcomers, house building, partnerships, and save/load (`to_dict` / `from_dict`).

## Conventions

- Rules: `docs/rules/Medieval_Dominion_Society_System.md`, `Medieval_Dominion_Family_and_Generational_System.md`, `Medieval_Dominion_Design_Decisions.md`; enforced by `medieval-rule-society-system` and `medieval-rule-family-generational-system` skills.
- People are data; nodes are only bodies (`Worker` later). Money moves only through `Treasury.transfer`; dead ancestors stay in `persons` for the family tree.
