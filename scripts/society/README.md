# scripts/society

Society, family and living-economy simulation (M01–M03: people, households, jobs, seasons, family, inheritance, items, living standards).

## Contents

- `person_data.gd` — `PersonData` (`RefCounted`): identity, sex, age, attributes (0–100), skills, job, household, family id, parents/partner, alive/departed flags, current activity, clothing slots, held tool, daily ration / meals eaten and carried packed food.
- `household_data.gd` — `HouseholdData`: members, stock (food, wood, stone), satisfaction, house level/capacity, orphan guardian, low-mood counter, living standard tier, house condition.
- `job_definition.gd` — `JobDefinition` (`Resource`): weights, base output, product, state resource, wage, required tool.
- `society_rules.gd` — `SocietyRules`: inheritance, age factor, aptitude, job output formula, fit stars.
- `population_manager.gd` — `PopulationManager` (`Node`): founds four couples, job assignment, season settlement (production with tool efficiency, consumption, reserves, sales/tax/fees, wages, loans, shortfall purchases, wear, household purchases in priority order, repairs, living standards, satisfaction, learning, aging, conceptions/births, deaths, equal inheritance, orphan guardianship, newcomers, house building, partnerships, item economy (`household_buy_item`, `equip_clothing`, `assign_tool`, `repair_tool`, `transfer_goods`), visual daily activity (`set_schedule_time`), and save/load (`to_dict` / `from_dict`). S6 public services (`service_open`, `service_cost`, `open_service` for school, church and healer; one-time treasury payment to the trader), school/home literacy, work knowledge, apprentice skill bonus, church religiousness drift and `population_goal()` (20 then 50). S7 representative day (`begin_season` takes the season's food ration out of household stock once and allocates it per person; workers carry the midday share as packed food; `set_schedule_time` serves breakfast, midday and evening meals from that ration; `process_season` only finishes uneaten rations, so food is never charged twice), partial rations on shortage, and spoilage of food above `food_storage_capacity()` recorded in `spoilage_records` / `summary["food_spoiled"]`. Optional M04 hooks via `attach_military(manager)`: militia work factor, soldier wages in the wage step, season progression, death/departure notifications and the professional-soldier civilian job guard. Emits `EventBus.season_processed` after each settlement.

## Conventions

- Rules: `docs/rules/Medieval_Dominion_Society_System.md`, `Medieval_Dominion_Family_and_Generational_System.md`, `Medieval_Dominion_Closed_Living_Economy.md`, `Medieval_Dominion_Design_Decisions.md`; enforced by `medieval-rule-society-system`, `medieval-rule-family-generational-system` and `medieval-rule-closed-living-economy` skills.
- People are data; nodes are only bodies (`Worker` later). Money moves only through `Treasury.transfer`; dead ancestors stay in `persons` for the family tree; daily routines are visual only (consumption settles once at season end).
