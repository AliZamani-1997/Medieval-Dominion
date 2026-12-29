---
name: medieval-rule-family-generational-system
description: "Family, Generational, and Inheritance System rules for Medieval Dominion. Load when implementing or changing Person/Family/Household relations, attributes, sex-based profiles, inheritance, marriage, birth limits, child work, independence, death, guardianship, or asset transfer."
agent_created: true
---

# Rule: Family and Generational System

**Source of truth:** `docs/rules/Medieval_Dominion_Family_and_Generational_System.md`. Read it for detailed formulas, profiles, and field definitions. Never edit `docs/` without asking the user explicitly.

## Final design decisions

Unique genetic, personality, cultural and skill attributes per person. Configurable sex-based statistical tendencies with substantial individual variation and no absolute job/property/inheritance restrictions. Genetic inheritance draws from both parents; cultural inheritance is separate with configurable maternal/paternal weights. Daughters and sons may follow different traditional assistance patterns but are restricted to no skill or occupation. Limited, age-appropriate child assistance. Independence eligible at age 18, not forced. Up to six children per family; family size influenced by economic capacity, living standard, housing, health and satisfaction, never guaranteed. Independent adults form new households with real recorded asset transfers. **Equal inheritance rights, equal shares, equal priority for daughters and sons**, including the family home and private assets. Government buildings, land, natural resources and public job positions stay under government ownership/employment systems. Dependent minors must have a support/guardianship mechanism if both parents die; if no dependents remain, household closes, private assets are inherited, government assets return to government.

## Data integrity and simulation invariants (20)

1. `PersonID`, `FamilyID` and `HouseholdID` are unique.
2. A person cannot be their own parent or child.
3. Family-tree relationships stay consistent in both directions.
4. Births never exceed the configured family-size limit.
5. No adult employment before configured adult age; child assistance stays within age and workload limits.
6. One active residential household per person.
7. Independence never erases original family relationships.
8. Genetic and cultural inheritance are processed separately; learned skills are never copied as genetic values.
9. Sex-based profiles never create absolute job, property or inheritance restrictions.
10. Equal inheritance treatment for daughters and sons.
11. Distributed inheritance never exceeds actual estate value.
12. Asset transfers debit source and credit destination exactly once; money transfers are recorded in the transaction ledger.
13. Government assets are never private family property; job positions are not duplicated by inheritance.
14. Dependent children never lack a valid care arrangement after both parents die.
15. A closed household has no active residents and no unprocessed assets.
16. Save/load preserves family-tree, household, ownership and inheritance consistency.

Use `docs/rules/Medieval_Dominion_Closed_Living_Economy.md` for all money and inventory transfers, and `Medieval_Dominion_Society_System.md` for population and seasonal integration.
