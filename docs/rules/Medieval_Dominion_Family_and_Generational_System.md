# Medieval Dominion — Family, Generational, and Inheritance System

**Document type:** Game systems design specification  
**Project:** Medieval Dominion  
**Engine:** Godot 4.x  
**Implementation language:** GDScript  
**Status:** Design baseline for implementation

---

## 1. Purpose and Scope

This document specifies the family and generational simulation for *Medieval Dominion*. It defines how people form families, have children, pass on inherited characteristics, participate in household life, become independent adults, and inherit property.

The system is designed to work with the project's existing society, population, household, resource, and closed-economy systems.

### 1.1 Design principles

- Every person is an independently simulated character with a unique identity and personal attributes.
- A **Family** represents kinship and generational relationships.
- A **Household** represents a residential and economic unit.
- Genetic inheritance, cultural inheritance, learned skills, and legal inheritance are separate systems.
- Sex-based trait profiles are statistical tendencies used by the fictional simulation, not absolute rules. Individual variation remains substantial.
- Daughters and sons have equal legal inheritance rights and equal priority.
- Children can contribute to household life in age-appropriate ways, but they are not treated as full adult workers.
- All economic transfers must use real assets and be recorded in the economy's transaction and inventory systems.

---

## 2. Core Domain Model

### 2.1 Person

Each person has a persistent `PersonID` and individual runtime state.

A person should contain or reference:

- Identity: `PersonID`, name, sex, date of birth, family relationships.
- Life state: age, health, alive/deceased status, current residence.
- Genetics: inherited biological potential and genetic variation.
- Personality: relatively stable behavioral traits.
- Skills: learned and experience-based capabilities.
- Culture: religion, customs, traditions, and household influence.
- Employment: current job, workplace, work availability.
- Inventory: personal possessions and carried items.
- Relationships: parents, children, spouse, siblings, and other social ties.

Do not combine all attributes into one undifferentiated trait list. Each category has a different source and update model.

### 2.2 Family

A `Family` represents a continuing kinship group across generations.

Suggested fields:

```gdscript
class_name FamilyData
extends RefCounted

var family_id: int
var father_id: int = -1
var mother_id: int = -1
var children_ids: Array[int] = []

var household_id: int = -1
var family_traits: Dictionary = {}
var living_standard: float = 0.0
var family_satisfaction: float = 0.0

var family_status: int
var family_history: Array[Dictionary] = []
```

The parent fields are relationship references, not a restriction on every possible future family structure. The initial game rules may use a two-parent family model.

### 2.3 Household

A `Household` is the active residential and economic unit. It owns or controls household inventory and has its own account under the closed-economy model.

A family and a household are not interchangeable:

- A family can continue after a child becomes independent.
- An adult child can establish a new household while remaining part of the original family tree.
- A household may contain family members and, if future rules allow, other residents.
- A household's economic state must not be confused with the family's genealogical identity.

---

## 3. Individual Attributes

### 3.1 Attribute categories

Use separate data structures for:

1. **Genetic attributes:** inherited biological potentials.
2. **Personality traits:** behavioral tendencies.
3. **Cultural traits:** learned or socially transmitted beliefs and customs.
4. **Skills:** abilities acquired through education, practice, and work.
5. **Economic state:** wealth, possessions, job, and household resources.
6. **Temporary state:** fatigue, hunger, illness, mood, and other changing conditions.

A person's wealth, job, skill level, or current satisfaction must not be treated as genetically inherited.

### 3.2 Example genetic attributes

- Strength
- Speed
- Technical aptitude
- Intellect (also learning potential)
- Resilience (stamina, health and physical resilience)

These values describe potential, not guaranteed performance. Actual performance is also affected by health, nutrition, age, training, working conditions, and equipment.

### 3.3 Example personality traits

- Diligence
- Discipline
- Sociability
- Responsibility
- Patience
- Curiosity
- Religious inclination

Traits are integers from 0 to 100. Personality traits are added after the MVP.

### 3.4 Skills

Skills are learned and must not be copied directly from parents at birth.

Examples:

- Farming
- Animal husbandry
- Woodcutting
- Mining and quarrying
- Construction
- Craftsmanship
- Trading
- Administration
- Literacy

Parents and family culture may influence a child's opportunities to learn a skill, but the child's actual skill value grows through training and experience.

---

## 4. Sex-Based Trait Profiles

The simulation may use different statistical profiles for female and male characters for selected traits. These profiles are design parameters for the fictional society and must not be implemented as rigid individual restrictions.

For example, the initial design may give:

- Female characters a higher average religious-inclination profile.
- Male characters a higher average physical-strength-potential profile.

Other traits should remain neutral unless a deliberate game-design decision is made to give them a different distribution.

### 4.1 Configurable profile data

Do not hard-code sex-based adjustments throughout gameplay scripts. Store them in a data resource.

Example conceptual structure:

```gdscript
class_name GenderTraitProfile
extends Resource

@export var sex: int
@export var trait_mean_offsets: Dictionary = {}
@export var trait_variation_scales: Dictionary = {}
```

The profile should define statistical parameters, such as a mean offset and variation scale. It should not define a fixed value for every member of a sex.

### 4.2 Individual variation

A character's final trait value must still depend on:

- Inherited parental values.
- Random genetic or developmental variation.
- Cultural environment.
- Personal experiences.
- Education and training, where relevant.

A profile changes a population-level tendency; it does not determine an individual's personality or abilities. Avoid rules such as “all women are religious” or “all men are strong.”

### 4.3 Balance and configuration

All profile parameters should be editable in Resources so they can be balanced or disabled without changing core simulation code.

The game should allow future scenarios or mods to use different cultural settings. Sex-based profile adjustments must not prevent a character from taking a job, learning a skill, owning property, or inheriting assets.

---

## 5. Inheritance of Personal Characteristics

Inheritance is divided into genetic and cultural channels.

### 5.1 Genetic inheritance

For a trait that is defined as genetically influenced, begin with a blend of the biological parents' corresponding values:

```text
base_value = (mother_value * mother_weight)
           + (father_value * father_weight)

inherited_value = base_value + genetic_variation
```

For born-with attributes, use the formula in the Society System (section 3).

Clamp the result to the valid range for that trait.

The variation term should be bounded and configurable. Avoid excessive random variation that makes siblings unrelated to their parents or makes generations unstable.

### 5.2 Applying the sex-based profile

After parental inheritance, apply the relevant profile adjustment to the child's sex. The adjustment should be modest and configurable.

Conceptually:

```text
child_trait = clamp(
    inherited_value + profile_offset + developmental_variation,
    trait_min,
    trait_max
)
```

Do not apply a profile adjustment twice. The order of operations must be consistent and covered by tests.

### 5.3 Cultural inheritance

Religion, customs, traditions, and household habits are primarily cultural rather than genetic.

A child may be influenced by:

- Both parents.
- Household practices.
- Community and local institutions.
- Education and religious institutions.
- Personal experiences.

The initial model may give the mother or father a stronger influence on selected cultural traits, but this must be a separate configurable rule from genetic inheritance.

For example, the initial design may use a stronger maternal influence on religious inclination. This is a cultural-transmission parameter, not a biological claim.

### 5.4 Daughter and son inheritance rules

Daughters and sons both inherit from **both parents**. The system may use different configurable cultural influence weights for selected traits, but neither sex should be restricted to inheriting only from the same-sex parent.

The initial design intent is:

- Daughters may receive a stronger maternal cultural influence for selected household or religious traditions.
- Sons may receive a stronger paternal cultural influence for selected household or occupational traditions.
- Genetic traits continue to draw from both parents.
- Skills remain learned rather than genetically copied.

These are tendencies, not guaranteed outcomes. A daughter can develop traits associated with her father, and a son can develop traits associated with his mother.

### 5.5 Sibling variation

Siblings should share parental influence but not receive identical trait values. Each birth should generate its own bounded variation using the same deterministic random-seed approach used by the simulation and save system.

---

## 6. Marriage and Family Formation

### 6.1 Eligibility

The initial game model should allow adults who meet the society's eligibility rules to form a marriage or household partnership.

The relationship system should represent mutual consent and compatibility. Do not make marriage an automatic consequence of reaching adulthood.

Potential factors:

- Adult status.
- Mutual willingness.
- Relationship and compatibility values.
- Household and housing availability.
- Economic readiness.
- Community or cultural rules, if enabled by the scenario.

### 6.2 Creating a family

When a new family is formed:

1. Create a new `FamilyID`.
2. Register the adult partners and their relationship references.
3. Create or assign a `HouseholdID`.
4. Create a separate household account and inventory.
5. Record any assets transferred by the partners or their previous households.
6. Preserve links to both partners' parents and siblings.

A new family must not erase the person's original family relationships.

---

## 7. Birth and Family Size

### 7.1 Maximum children

The initial family-size limit is **six children per family**.

The limit must be checked by the birth system before creating a child. The definition of the count should be consistent; the recommended default is to count all children recorded as born to the family, including deceased children, so the limit cannot be bypassed by death.

### 7.2 Factors affecting the likelihood of having children

The number of children should depend on the family's circumstances rather than a guaranteed fixed sequence.

Potential factors include:

- Household wealth and stable income.
- Food reserves.
- Housing capacity and condition.
- Living standard.
- Family satisfaction.
- Parents' health and age.
- Current number of dependent children.
- Scenario-specific fertility settings.

Better economic conditions and quality of life may increase the family's capacity or likelihood to raise more children. They must not guarantee a birth.

### 7.3 Quality of life and family size

More children increase household consumption and care requirements. If household resources do not grow accordingly, the family's living standard and satisfaction may decline.

The simulation should therefore model a meaningful relationship between:

- Available resources.
- Number of dependents.
- Housing capacity.
- Care capacity.
- Household income.
- Family well-being.

---

## 8. Child Development and Household Contribution

Children progress through age bands. The ages below are the initial design values and should be configurable.

| Age | Stage | Expected simulation behavior |
|---|---|---|
| 0–5 | Early childhood | Fully dependent; no work contribution |
| 6–9 | Learning | Learning, social development, and simple non-production activities |
| 10–13 | Early assistance | Limited, age-appropriate household assistance |
| 14–17 | Older child | Greater household assistance, learning, and preparation for adult life |
| 18+ | Adult | Eligible for independent household formation and adult employment |

Children must not be treated as full adult workers. Their contribution should be limited, non-hazardous, and secondary to development and education.

### 8.1 Family assistance patterns

The initial fictional society may use a traditional household pattern in which:

- Daughters are more likely to learn or assist with activities associated with their mother.
- Sons are more likely to learn or assist with activities associated with their father.

This is a default social pattern, not a hard-coded job restriction. Children of either sex may learn any available skill and later choose any eligible occupation.

### 8.2 Contribution model

A child's household contribution can be calculated from:

- Age band.
- Health and energy.
- Relevant learned skill.
- Available time.
- Parent or household task assignment.
- Education and development priorities.

Do not allow child assistance to exceed configured limits or replace the need for adult workers.

---

## 9. Adult Independence and New Households

### 9.1 Eligibility at adulthood

At age 18, a child becomes eligible to establish an independent life. Reaching 18 does not force an immediate departure from the family home.

The character may:

- Continue living with the parents.
- Work and contribute to the original household.
- Save personal wealth.
- Form a new partnership or family.
- Establish a new household when housing and economic conditions permit.

### 9.2 Creating an independent household

When an adult child becomes independent:

1. Create a new `HouseholdID`.
2. Create a separate household account and inventory.
3. Preserve the character's original `FamilyID` and family-tree relationships.
4. Transfer only the money, goods, tools, or other assets actually provided.
5. Deduct transferred assets from the original owner or household.
6. Assign a new family relationship record if the character forms a new family.

The transfer must be recorded in the transaction ledger and inventory system. Assets must never be duplicated.

### 9.3 Starting support

Parents may provide a configurable starting contribution, such as:

- Money.
- Food or fuel reserves.
- Basic household goods.
- Work tools.
- A property or housing arrangement, if available.

The contribution depends on the parents' actual assets and must not create resources from nothing.

---

## 10. Equal Inheritance for Daughters and Sons

### 10.1 Core rule

**Daughters and sons have equal inheritance rights and equal priority.**

Sex must not affect:

- Eligibility to inherit.
- Inheritance priority.
- Inheritance share.
- Eligibility to receive the family home.
- Eligibility to receive business assets, tools, or other property.
- Eligibility to continue a parent's occupation or apply for a released position.

The inheritance system must not favor sons over daughters or daughters over sons.

### 10.2 Distribution rules

When a parent dies, the inheritance system should identify eligible heirs and distribute the deceased person's inheritable estate according to the game's inheritance rules.

For the initial equal-share model:

```text
share_per_heir = distributable_estate / eligible_heir_count
```

A surviving partner keeps the home and money; this division happens after both partners have died. Amounts are integer hundredths of a coin.

If an asset cannot be divided physically, the system may:

- Assign it to one heir by agreement or a neutral selection rule and compensate the others with equivalent value, if available.
- Sell the asset through a valid market transaction and divide the actual proceeds.
- Keep the asset jointly owned, if joint ownership is supported.

Do not create money or substitute goods to make an inheritance appear equal. If the estate cannot be divided exactly, record the remainder and apply a consistent rounding policy.

### 10.3 Family home

Daughters and sons must have equal eligibility to inherit the family home.

If multiple heirs exist, the home may be:

- Jointly inherited.
- Assigned to one heir with compensation to the others.
- Sold and its actual proceeds divided equally.

The choice must follow a neutral rule or a recorded agreement, not sex.

### 10.4 Occupation and work positions

A parent's job title or government work position is not itself a transferable physical asset.

On the parent's death:

- The person's employment record closes.
- A government-controlled job position becomes available according to normal hiring rules.
- An heir may apply for the position if qualified.
- Skills and experience may be learned or culturally transmitted, but the job position is not automatically inherited.
- Privately owned business assets may be inherited under the equal inheritance rules.

This keeps inheritance of property separate from eligibility for employment.

---

## 11. Death of Parents and Orphaned Children

### 11.1 One surviving parent

If one parent dies and the other remains alive:

- The surviving parent remains responsible for dependent children under the household rules.
- The deceased parent's estate is processed by the inheritance system.
- The household continues unless its residential or economic state requires a change.

### 11.2 Both parents deceased while children are minors

If both parents die while one or more children are under 18:

- Mark the family as `ORPHANED` or an equivalent state.
- Keep the children registered in the family tree.
- Preserve available family assets for their support, subject to the inheritance rules.
- Use a government or community guardian/support mechanism.
- Keep children in the family home when it is safe, available, and economically viable.
- If the home cannot be maintained, move the children to an appropriate supported household or care arrangement.

The government must not automatically seize all family assets while dependent children still require support.

### 11.3 No dependent children remain

If both parents are deceased and no dependent children remain:

- Close the original household if it has no remaining residents.
- Process private assets through the inheritance system.
- Return government-owned buildings and public assets to government control.
- Release government job positions for normal reassignment.
- Preserve the family's historical and genealogical record.

Do not confuse government ownership of public assets with private family property.

---

## 12. Property Ownership and Asset Categories

The family system must respect the project's ownership model.

| Asset category | Ownership and inheritance behavior |
|---|---|
| Government land and natural resources | Remain government-owned unless a separate land-tenure rule says otherwise |
| Government buildings | Remain government-owned |
| Private household money | Inheritable under equal-share rules |
| Private food and fuel reserves | Inheritable and available for dependent support |
| Private tools and goods | Inheritable under equal-share rules |
| Personal possessions | Processed as part of the person's estate |
| Public job position | Released for normal reassignment; not inherited as property |
| Private business assets | Inheritable under equal-share rules |
| Skills and experience | Remain personal capabilities; they are not transferred as inventory |

Ownership and custody must remain separate. An item carried by a person is not necessarily owned by that person.

---

## 13. Suggested Godot Project Structure

```text
Society/
├── Person/
│   ├── PersonData.gd
│   ├── PersonGenetics.gd
│   ├── PersonTraits.gd
│   ├── PersonSkills.gd
│   ├── PersonCulture.gd
│   └── PersonRelations.gd
│
├── Family/
│   ├── FamilyData.gd
│   ├── FamilyManager.gd
│   ├── FamilyRelations.gd
│   ├── MarriageManager.gd
│   ├── BirthManager.gd
│   ├── GeneticsManager.gd
│   ├── GenderTraitProfile.gd
│   ├── CulturalInheritanceManager.gd
│   ├── ChildDevelopmentManager.gd
│   ├── FamilyWorkManager.gd
│   ├── IndependenceManager.gd
│   └── InheritanceManager.gd
│
├── Household/
│   ├── HouseholdData.gd
│   ├── HouseholdManager.gd
│   └── HouseholdEconomy.gd
│
└── Population/
    ├── PopulationManager.gd
    ├── AgingManager.gd
    └── DeathManager.gd
```

### 13.1 Static definitions and runtime state

Use Godot `Resource` files for static definitions and configuration:

- Trait definitions and valid ranges.
- Sex-based statistical profiles.
- Cultural inheritance weights.
- Child development age bands.
- Family-size limit.
- Inheritance policy.
- Scenario-specific marriage and household rules.

Use runtime objects such as `RefCounted` or suitable node-based managers for:

- Individual person state.
- Family state.
- Household state.
- Birth, marriage, death, and inheritance events.

Do not store mutable per-person runtime state inside a shared Resource definition.

### 13.2 Manager responsibilities

| Manager | Responsibility |
|---|---|
| `FamilyManager` | Create, update, and close family records |
| `MarriageManager` | Eligibility, consent, partnership, and family formation |
| `BirthManager` | Birth eligibility, child creation, and family-size validation |
| `GeneticsManager` | Genetic inheritance and bounded variation |
| `CulturalInheritanceManager` | Transfer of culture, religion, customs, and family traditions |
| `ChildDevelopmentManager` | Age stages and development |
| `FamilyWorkManager` | Limited household assistance by children |
| `IndependenceManager` | Adult independence and new household creation |
| `InheritanceManager` | Estate calculation and equal distribution |
| `AgingManager` | Age progression |
| `DeathManager` | Death events and dependent-care transitions |
| `HouseholdEconomy` | Household accounts, inventories, and economic transfers |

---

## 14. Simulation Events

Use explicit events so other systems can react without tightly coupling every manager.

Suggested events:

```text
person_became_adult(person_id)
marriage_registered(partner_a_id, partner_b_id, family_id)
child_born(child_id, family_id, mother_id, father_id)
child_age_stage_changed(person_id, old_stage, new_stage)
child_started_household_assistance(person_id, household_id)
person_became_independent(person_id, old_household_id, new_household_id)
person_died(person_id)
inheritance_opened(deceased_person_id, estate_id)
inheritance_distributed(estate_id, heir_ids)
family_became_orphaned(family_id)
household_closed(household_id)
```

Events should be emitted only after the corresponding state transition has been validated and committed.

---

## 15. Data Integrity and Simulation Invariants

The following rules must always hold:

1. Every `PersonID`, `FamilyID`, and `HouseholdID` is unique.
2. A person cannot be registered as their own parent or child.
3. Family-tree relationships must remain consistent in both directions.
4. A birth cannot exceed the configured family-size limit.
5. A child cannot be assigned adult employment before reaching the configured adult age.
6. Child assistance must remain within age and workload limits.
7. A person can belong to only one active residential household at a time, unless a future multi-residence feature explicitly changes this rule.
8. Becoming independent must not erase original family relationships.
9. Genetic inheritance and cultural inheritance must be processed separately.
10. Learned skills must not be copied as genetic values.
11. Sex-based profiles must not create absolute job, property, or inheritance restrictions.
12. Daughters and sons must receive equal inheritance treatment.
13. Total distributed inheritance must never exceed the estate's actual value.
14. Asset transfers must debit the source owner and credit the destination owner exactly once.
15. Money transfers must be recorded in the transaction ledger.
16. Government-owned assets must not be treated as private family property.
17. A job position must not be duplicated by inheritance.
18. Dependent children must not be left without a valid care arrangement after both parents die.
19. A closed household must have no active residents and no unprocessed assets.
20. Save/load must preserve family-tree, household, ownership, and inheritance consistency.

---

## 16. Save-System Requirements

Persist at least:

- Person IDs and individual attributes.
- Parent, child, spouse, and sibling references.
- Family records and family history.
- Household membership and household accounts.
- Genetic and cultural inheritance results.
- Age and development stage.
- Marriage and birth history.
- Estate records and inheritance distributions.
- Guardian or dependent-care assignments.
- Relevant random seeds or generated outcomes needed for deterministic continuation.

On load, validate references and invariants before allowing the simulation to advance.

---

## 17. Testing Plan

### 17.1 Family and relationship tests

- Create a family with two adult partners.
- Register a marriage and verify both relationship records.
- Create a child and verify parent-child references.
- Verify that a child can remain linked to the original family after becoming independent.

### 17.2 Inheritance tests

- Verify that a child receives genetic contributions from both parents.
- Verify that bounded variation stays within configured limits.
- Verify that cultural influence is calculated separately from genetic inheritance.
- Verify that daughters and sons use the same inheritance eligibility and share rules.
- Verify that inheritance rounding does not create or destroy estate value.

### 17.3 Development tests

- Verify all age-stage transitions.
- Verify that children under the assistance age do not contribute work.
- Verify that assistance remains limited and does not count as full employment.
- Verify that adulthood enables, but does not force, independence.

### 17.4 Economy and death tests

- Verify that household formation transfers real assets without duplication.
- Verify that a family with six children cannot create a seventh under the initial rule.
- Verify that the death of one parent does not incorrectly close the household.
- Verify that dependent children receive a valid support arrangement after both parents die.
- Verify that public assets return to government control while private assets follow inheritance rules.
- Verify that government job positions are released rather than duplicated or automatically inherited.

---

## 18. Implementation Roadmap

Recommended implementation order:

1. Implement `PersonData`, `PersonRelations`, and persistent IDs.
2. Implement `FamilyData` and `HouseholdData` as separate entities.
3. Implement family-tree relationship validation.
4. Implement trait definitions and configurable profiles.
5. Implement genetic inheritance with bounded variation.
6. Implement cultural inheritance as a separate system.
7. Implement marriage and family formation.
8. Implement birth and the six-child family limit.
9. Implement age progression and child development stages.
10. Implement limited household assistance.
11. Implement adult independence and household asset transfers.
12. Implement estate creation and equal inheritance for daughters and sons.
13. Implement orphaned-child support and household closure.
14. Add save/load validation and automated invariant tests.
15. Integrate all events with the existing society and closed-economy simulation.

---

## 19. Relationship to Other Project Documents

This document complements, rather than replaces:

- `Medieval_Dominion_Roadmap.md` — project milestones and overall development direction.
- `Medieval_Dominion_Society_System.md` — population, jobs, household society, and social simulation.
- `Medieval_Dominion_Resource_Economy.md` — resource ownership, production, and processing.
- `Medieval_Dominion_Closed_Living_Economy.md` — household accounts, inventories, daily needs, transactions, and economic invariants.

When implementing this system, use the closed-economy document for all money and inventory transfers. Use the society document for population and seasonal simulation integration.

---

## 20. Final Design Decisions

The current family-system baseline is:

- Each person has unique genetic, personality, cultural, and skill attributes.
- Selected traits may have configurable sex-based statistical tendencies, while preserving substantial individual variation.
- Genetic inheritance draws from both parents.
- Cultural inheritance is separate and may use configurable maternal or paternal influence weights for selected traits.
- Daughters and sons may follow different traditional family-assistance patterns, but neither is restricted to a particular skill or occupation.
- Children provide only limited, age-appropriate household assistance.
- At age 18, a child becomes eligible for independence but is not forced to leave immediately.
- A family may have up to six children.
- Family size is influenced by economic capacity, living standard, housing, health, and satisfaction; better conditions do not guarantee births.
- Independent adults can establish new households with real, recorded asset transfers.
- Daughters and sons have **equal inheritance rights, equal shares, and equal priority**.
- The family home and other private assets follow the same sex-neutral inheritance rules.
- Government buildings, land, natural resources, and public job positions remain governed by the ownership and employment systems.
- If both parents die while children are minors, a support or guardianship mechanism must protect the dependents.
- If no dependents remain, the household can close, private assets are inherited, and government assets return to government control.
