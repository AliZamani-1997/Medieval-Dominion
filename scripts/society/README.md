# scripts/society

Society System runtime code (M01 MVP: people, households, jobs, season settlement).

## Contents

- `person_data.gd` — `PersonData` (`RefCounted`): identity, sex, age, attributes (0–100), skills, job, household, family links.
- `household_data.gd` — `HouseholdData`: members, stock (food, wood, stone), satisfaction, house level/capacity.
- `job_definition.gd` — `JobDefinition` (`Resource`): weights, base output, product, state resource, wage.
- `society_rules.gd` — `SocietyRules`: inheritance, age factor, aptitude, job output formula, fit stars.
- `population_manager.gd` — `PopulationManager` (`Node`): founds four couples, assigns jobs, runs the season settlement (production, consumption, sales/tax/fees, wages, satisfaction, skills).

## Conventions

- Rules come from `docs/rules/Medieval_Dominion_Society_System.md` and `docs/rules/Medieval_Dominion_Design_Decisions.md`; enforced by the `medieval-rule-society-system` skill.
- People are data; nodes are only bodies (`Worker` later). Money moves only through `Treasury.transfer`.
