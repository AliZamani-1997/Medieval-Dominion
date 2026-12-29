# Medieval Dominion — Soldier System
## Technical Design Document

**Document:** `Medieval_Dominion_Soldier_System.md`  
**Project:** Medieval Dominion  
**Engine:** Godot 4.x Stable  
**Language:** GDScript  
**Status:** Architecture Design  
**Scope:** Individual soldier identity, attributes, skills, service lifecycle, needs, morale, progression, and integration with the wider simulation.

---

## 1. Purpose

The Soldier System defines how an individual person participates in military service while remaining a persistent member of the world's society.

A soldier is not a disposable unit archetype. Each soldier is an identifiable person with personal attributes, skills, needs, relationships, history, equipment, and a service record.

The system must support both:

- **Professional soldiers:** people whose primary occupation is permanent military service.
- **Citizen militia:** ordinary citizens temporarily mobilized for military service and later returned to civilian life.

The Soldier System owns the military-service profile of a person. It does not replace the Society Person, Family, Household, Military Unit, or Equipment systems.

## 2. Design Principles

1. **One person, one identity.** A soldier is always the same `Person` entity used by the Society System.
2. **Separate identity from service.** Becoming a soldier changes a person's service status, not their identity or family relationships.
3. **Individual simulation.** Every soldier retains individual attributes and a persistent record, even when distant simulation is simplified.
4. **Equipment-driven capabilities.** Equipment contributes to performance, but does not replace personal skill, health, or experience.
5. **Data-driven definitions.** Skills, service policies, training programs, and role profiles are configurable Resources.
6. **Shared economy.** Wages, provisioning, equipment ownership, purchases, repairs, and compensation use the existing Economy and transaction ledger.
7. **Simulation-scale consistency.** Near and distant simulation must preserve the same important outcomes and invariants.
8. **No duplicate systems.** Person identity, family, household, inventory ownership, and equipment instances remain authoritative in their existing systems.

## 3. System Boundaries

### 3.1 Soldier System responsibilities

- Soldier service profile and current service status.
- Military-specific attributes and derived performance values.
- Military skills, training progress, and experience.
- Soldier role assignment and eligibility evaluation.
- Morale, discipline, fatigue, and service readiness.
- Military service history and personal records.
- Soldier-specific needs and service-related effects.
- Professional recruitment, militia mobilization participation, leave, discharge, and retirement workflows.
- Soldier availability and eligibility information exposed to Military Unit management.

### 3.2 Responsibilities owned by other systems

| System | Owns |
|---|---|
| Society / Person | Identity, age, general health, general traits, personal history |
| Family System | Family relationships, marriage, children, inheritance |
| Household System | Household membership, home, household economy |
| Economy System | Money, wages, expenses, prices, transactions, taxes |
| Inventory System | Item custody and inventory locations |
| Equipment System | Equipment definitions, instances, ownership, durability, repair, recovery, salvage |
| Military Unit System | Units, membership, formations as game data, commanders, unit-level orders |
| World / Navigation | World position, navigation, terrain and travel |
| Challenge System | Detection and lifecycle of simulation challenges and events |

The Soldier System may request actions from these systems, but must not silently modify their authoritative data.

## 4. Relationship to Person

Every soldier references exactly one existing Person record.

```text
Person
 ├── Identity
 ├── Age and Life Stage
 ├── General Traits
 ├── General Health
 ├── Skills
 ├── Family Relations
 ├── Household Membership
 ├── Personal Inventory
 └── Soldier Service Profile (when applicable)
```

A person may have a Soldier Service Profile while serving. The profile can be inactive, active, suspended, or archived according to the service lifecycle.

Do not create a second person record when a citizen joins the militia or becomes a professional soldier.

### 4.1 Identity invariants

- `person_id` is globally unique and never changes.
- A person cannot have two active Soldier Service Profiles.
- A person cannot be an active professional soldier and an active militia member at the same time.
- Service transitions never duplicate or replace family relationships.
- A person's civilian occupation and household membership are preserved when temporarily mobilized, subject to recorded availability and economic effects.

## 5. Soldier Service Profile

`SoldierServiceProfile` stores military-specific information linked to a Person.

Suggested fields:

| Field | Description |
|---|---|
| `service_profile_id` | Unique service-profile identifier |
| `person_id` | Reference to the Society Person |
| `service_type` | Professional or Militia |
| `service_status` | Current service lifecycle state |
| `recruitment_date` | Date service began |
| `service_start_date` | Start of current service period |
| `service_end_date` | End date, if applicable |
| `rank_id` | Configurable rank reference, if ranks are enabled |
| `assigned_role_id` | Current military role |
| `unit_id` | Current unit, if assigned |
| `commander_person_id` | Current commander reference, if applicable |
| `training_state` | Current training status |
| `morale_state` | Current morale evaluation |
| `readiness_state` | Current readiness evaluation |
| `service_history_ids` | References to service history records |

Use stable IDs rather than storing duplicated copies of Person, Unit, or Equipment data.

## 6. Service Types

### 6.1 Professional Army

Professional soldiers serve as a continuing occupation.

Characteristics:

- Receive regular wages from the government.
- Require ongoing provisioning and maintenance.
- Can participate in scheduled training.
- Can be assigned to units and service roles.
- Use government-owned equipment or other equipment explicitly assigned to them.
- Have service progression and a persistent service record.
- Their service creates a continuing cost for the government.

Professional service must be represented as an occupation/employment relationship integrated with the existing Society and Economy systems.

### 6.2 Citizen Militia

Militia members are ordinary citizens temporarily called into service.

Characteristics:

- Retain their original Person identity.
- Retain family and household relationships.
- Retain their civilian occupation record.
- May have reduced civilian work availability while mobilized.
- May receive compensation according to the mobilization policy.
- May use privately owned equipment if the owner authorizes its service use.
- Return to civilian life when the mobilization period ends.

Militia service must not automatically transfer private equipment ownership to the government.

### 6.3 Service type comparison

| Feature | Professional | Militia |
|---|---|---|
| Primary occupation | Military service | Civilian occupation |
| Service duration | Continuing until transition | Temporary |
| Regular military wages | Yes, by policy | By mobilization policy |
| Ongoing training | Supported | Limited or scheduled |
| Civilian work | Normally unavailable as primary work | Reduced or suspended while mobilized |
| Family identity | Preserved | Preserved |
| Personal equipment | Supported | Supported |
| Return to civilian work | Through service transition | Expected after demobilization |

## 7. Service Lifecycle

Suggested service states:

```text
Civilian
  ├── RecruitmentPending
  │     ├── ActiveProfessional
  │     └── RecruitmentRejected
  │
  └── MobilizationPending
        ├── ActiveMilitia
        ├── MobilizationRejected
        └── MobilizationCancelled

ActiveProfessional
  ├── OnLeave
  ├── TemporarilyUnavailable
  ├── DischargePending
  └── Retired

ActiveMilitia
  ├── TemporarilyUnavailable
  ├── DemobilizationPending
  └── Demobilized

Discharged / Retired / Demobilized
  └── Civilian (where the person's life stage and circumstances allow)
```

The implementation may use a smaller state set initially, but transitions must be explicit and validated.

### 7.1 Recruitment workflow

1. Player or government policy creates a recruitment request.
2. Candidate eligibility is evaluated.
3. Candidate receives or accepts an offer according to the chosen game rules.
4. Economy validates wage and ongoing budget requirements.
5. Service profile is created or activated.
6. Person's occupation availability is updated through Society.
7. Equipment and unit assignment can be performed.
8. A service history entry is recorded.

A failed recruitment must not leave partial employment, wage, inventory, or unit-membership changes.

### 7.2 Militia mobilization workflow

1. Military system creates a mobilization request.
2. Candidate citizens are evaluated.
3. Eligible citizens are selected or assigned according to player decisions and configured rules.
4. Household and civilian-work effects are calculated.
5. Compensation and provisioning rules are confirmed.
6. Citizen enters active militia service.
7. Equipment is assigned or temporarily registered for service use.
8. Unit membership is established.
9. At the end of mobilization, service is closed and civilian status is restored.

The existing Mobilization Request states remain authoritative:

`Draft`, `PendingApproval`, `Approved`, `InProgress`, `Completed`, `Cancelled`.

### 7.3 Discharge, demobilization, and retirement

- Demobilization ends the temporary militia service period.
- Discharge ends professional service.
- Retirement ends professional service based on configurable eligibility or policy.
- A transition must settle outstanding wages, compensation, issued items, and equipment custody.
- Personal equipment remains privately owned unless a separate valid transaction changes ownership.
- Government-owned equipment returns to an authorized government inventory.
- The person's family, household, and personal identity remain intact.

## 8. Individual Attributes

Attributes should distinguish between permanent or slowly changing characteristics and temporary conditions.

### 8.1 Personal attributes

These are primarily sourced from Society:

- Age and life stage.
- General health.
- Genetic and personality traits.
- General physical capabilities.
- General skills and learned abilities.
- Cultural background and personal relationships.

Do not duplicate these values in the Soldier System. Use references or a controlled read interface.

### 8.2 Military-specific attributes

Suggested military attributes:

| Attribute | Meaning |
|---|---|
| `military_experience` | Accumulated experience from service and training |
| `discipline` | Consistency in following assigned rules and duties |
| `cohesion_affinity` | Ability to work effectively as part of a group |
| `leadership` | Potential for leadership responsibilities |
| `service_reliability` | Historical consistency in fulfilling service duties |
| `stress_resilience` | Ability to maintain performance under difficult simulated conditions |

These values should be bounded and configurable. They should not be treated as immutable personality labels.

### 8.3 Temporary condition values

- Fatigue
- Readiness
- Morale
- Stress
- Temporary injury or health limitation
- Food and provisioning status
- Equipment condition
- Rest status

Temporary conditions should be updated through scheduled simulation events rather than recalculated every rendered frame.

## 9. Derived Performance Model

A soldier's capabilities are calculated from multiple sources.

```text
Soldier Performance
 ├── Person Attributes
 ├── Relevant Skills
 ├── Military Experience
 ├── Current Health and Condition
 ├── Fatigue and Readiness
 ├── Morale and Discipline
 ├── Assigned Equipment
 ├── Equipment Condition
 ├── Role Compatibility
 └── Unit Context
```

The Soldier System should expose derived values to the Military Unit and encounter simulation systems.

Examples of abstract derived values:

- General service effectiveness
- Role suitability
- Movement capability
- Endurance
- Equipment handling proficiency
- Defensive readiness
- Group reliability

### 9.1 Calculation rules

- Equipment must influence relevant capabilities, not every attribute.
- Personal skill must remain meaningful even with high-quality equipment.
- Poor equipment condition can reduce the benefit of an item.
- Fatigue and health limitations can reduce temporary effectiveness.
- Morale and discipline should influence group reliability through configurable modifiers.
- Unit context may influence group-level outcomes without rewriting the soldier's personal attributes.
- Derived values must not be stored as permanent facts if they can be recalculated from authoritative inputs.

Use a centralized `SoldierPerformanceCalculator` with versioned formulas and configurable weights. Keep the model suitable for game balance rather than attempting real-world combat prediction.

## 10. Military Skills

Military skills are learned abilities, not genetic traits.

Suggested initial skill categories:

| Skill | Purpose |
|---|---|
| General Military Training | General familiarity with military service |
| Equipment Handling | Familiarity with assigned equipment categories |
| Physical Conditioning | Service endurance and conditioning |
| Discipline Training | Consistency in following unit rules |
| Group Coordination | Working effectively within a unit |
| Mounted Service | Optional skill for mounted roles |
| Logistics and Support | Handling assigned support duties |
| Leadership | Coordinating other people, where eligible |

The project may begin with fewer skills and expand later.

### 10.1 Skill data

A `SkillDefinition` Resource may include:

- `skill_id`
- Display name and description
- Skill category
- Minimum and maximum level
- Experience curve
- Eligible training programs
- Related role tags
- Configurable performance contribution
- Prerequisite skills, if required

A person's skill record stores current level, experience, and training history.

### 10.2 Skill progression

Skills can improve through:

- Scheduled training.
- Repeated relevant service activities.
- Mentoring by qualified people.
- Scenario outcomes and service experience.

Progression should be gradual and bounded. Repeating a trivial activity should not produce unlimited skill growth.

### 10.3 Skill and role distinction

A role is an assignment or responsibility. A skill is a learned capability.

A soldier may be eligible for several roles, and a role may require a combination of skills, health/readiness conditions, and compatible equipment.

## 11. Roles and Specialization

Do not make soldiers permanently locked into predefined classes.

Roles are configurable assignments based on a combination of:

- Skills
- Personal attributes
- Current condition
- Equipment compatibility
- Training
- Unit requirements

Suggested role categories for the game:

- General infantry
- Ranged support
- Mounted service
- Reconnaissance and scouting
- Defensive support
- Logistics and transport
- Engineering and construction support
- Unit leadership

These are gameplay role labels, not immutable soldier classes.

### 11.1 Role eligibility

`RoleEligibilityEvaluator` checks:

- Required skill levels.
- Required training.
- Minimum readiness.
- Health limitations.
- Equipment compatibility.
- Service type restrictions.
- Unit vacancies and policy rules.

The evaluator returns eligibility, missing requirements, and a suitability score. It should not silently assign a role.

### 11.2 Role changes

A soldier can change roles when requirements are met. Role changes should:

- Be recorded in service history.
- Update relevant training requirements.
- Revalidate equipment compatibility.
- Avoid erasing prior skills or experience.
- Respect unit assignment rules.

## 12. Training System

Training is a scheduled activity integrated with the simulation clock.

### 12.1 Training programs

A `TrainingProgram` Resource may define:

- Program ID and name.
- Eligible service types.
- Required facilities, if any.
- Duration.
- Required instructors or staff, if any.
- Skill targets.
- Readiness and fatigue effects.
- Government cost.
- Completion conditions.

### 12.2 Training lifecycle

```text
NotScheduled
  → Scheduled
  → InProgress
  → Completed

Scheduled / InProgress
  → Paused
  → Cancelled
```

### 12.3 Training rules

- Training consumes time and may create economic costs.
- Training can increase fatigue and require recovery.
- A soldier cannot participate in incompatible activities simultaneously.
- Training completion and skill awards must be idempotent.
- Training results must be saved.
- Militia training availability is configurable and normally more limited than professional training.

## 13. Morale, Discipline, and Readiness

These are related but separate concepts.

### 13.1 Morale

Morale represents a soldier's current willingness and confidence to continue assigned service.

Potential influences:

- Food and provisioning reliability.
- Wage payment reliability.
- Rest and fatigue.
- Health and recovery.
- Equipment availability and condition.
- Unit cohesion.
- Leadership quality.
- Recent simulation outcomes.
- Household concerns and time away from family.
- Perceived service conditions.

Morale should be dynamic and recoverable. Avoid permanent morale penalties from a single event.

### 13.2 Discipline

Discipline represents consistency in following assigned duties and unit rules.

Potential influences:

- Training.
- Leadership and supervision.
- Service experience.
- Unit standards.
- Recent disciplinary history.
- Service conditions.

Discipline is not the same as morale. A soldier can have high discipline but low morale, or high morale but limited discipline.

### 13.3 Readiness

Readiness summarizes whether a soldier is currently available for assigned service.

Possible states:

- Ready
- ReadyWithLimitations
- Resting
- Training
- TemporarilyUnavailable
- Recovering
- Unavailable

Readiness is an evaluation of health, fatigue, provisioning, equipment, and current activity. It should not be used as a replacement for those underlying values.

## 14. Needs and Daily Life

Soldiers remain people in the Society simulation.

Their needs include the needs already defined by the Society and Closed Living Economy systems:

- Food
- Water, if implemented
- Rest and sleep
- Warmth and clothing
- Health and recovery
- Safety
- Social connection
- Family contact
- Personal and household obligations

### 14.1 Professional soldiers

Professional soldiers may live in assigned military housing or remain attached to a household, depending on the game's housing rules.

The system must not assume every professional soldier has no family.

### 14.2 Militia members

Militia members retain their household membership.

Mobilization can affect:

- Time available for civilian work.
- Household production.
- Household income.
- Care responsibilities.
- Household satisfaction.
- Food and personal provisioning.

The Household System remains responsible for household outcomes. The Soldier System only reports service-related availability and costs.

### 14.3 Provisioning

Military food and supply distribution must use the shared inventory and economy systems.

- Consuming supplies reduces the appropriate inventory.
- Transfers between government stores and a soldier or unit are recorded.
- No supply item may be counted simultaneously in two inventories.
- Personal and government-owned supplies remain distinguishable.

## 15. Wages, Compensation, and Service Costs

All money movements use the Economy System and transaction ledger.

### 15.1 Professional wages

Professional service may include:

- Base wage.
- Configurable rank or responsibility modifiers.
- Payment schedule.
- Unpaid or delayed wage records.
- Government budget validation.

A wage is an actual transaction, not a display-only statistic.

### 15.2 Militia compensation

Militia compensation may account for:

- Time in service.
- Missed civilian work.
- Service duration.
- Government-provided supplies.
- Authorized use of privately owned equipment.
- Configured compensation policy.

The purchase price of a privately owned item must not automatically determine its service compensation.

### 15.3 Private equipment compensation

When a militia member uses privately owned equipment:

- Ownership remains with the citizen.
- Custody or service assignment is recorded separately.
- The compensation policy evaluates the approved use period and item condition.
- Any damage or loss is recorded against the same equipment instance.
- Compensation is paid only through an explicit economy transaction.
- No ownership transfer occurs unless a separate purchase or transfer transaction is completed.

## 16. Personal Equipment Integration

The Soldier System does not define or manufacture equipment. It connects a soldier to the Equipment System.

A soldier's equipment loadout may include configurable categories such as:

- Main equipment slot.
- Secondary equipment slot.
- Protective equipment slots.
- Clothing and uniform slots.
- Utility and support slots.

The actual slot definitions belong to the Equipment System.

### 16.1 Customization

The project supports both:

- Individual soldier customization.
- Equipment Templates for group assignment.

After a template is applied, each soldier has an independent loadout. Later template edits must not silently overwrite existing individual loadouts.

### 16.2 Equipment ownership and custody

Keep these concepts separate:

- **Owner:** person, household, or government entity that legally owns the item.
- **Custodian:** person or inventory currently holding the item.
- **Assignment:** the service relationship allowing a soldier to use the item.
- **Location:** current storage or world location.

The Soldier System stores references to assignments, not duplicate equipment records.

### 16.3 Equipment condition

Equipment condition and durability are authoritative in the Equipment System.

The Soldier System reads those values when calculating readiness and derived performance. Repair, recovery, production, and salvage remain owned by the Equipment System.

## 17. Health, Injury, and Recovery

General health belongs to the Person/Society system.

The Soldier System may request or receive service-related health events, but must not maintain a conflicting health total.

Suggested service availability effects:

- Fully available.
- Available with limitations.
- Temporarily recovering.
- Unavailable for service.

Recovery may require time, rest, care, and resources according to the broader health simulation.

Keep injury and recovery mechanics abstract and appropriate to the game's chosen content rating. The Soldier System does not need graphic injury descriptions or real-world medical procedures.

## 18. Experience and Service History

Every soldier should have a persistent service record.

Suggested record categories:

- Recruitment and service transitions.
- Unit assignments.
- Role assignments and changes.
- Training completed.
- Skill progression milestones.
- Wage and compensation history references.
- Equipment assignment history references.
- Recognitions or service achievements.
- Leave, discharge, demobilization, and retirement.
- Major simulation events involving the soldier.

A history entry should contain:

- Unique event ID.
- Person ID.
- Event type.
- Simulation timestamp.
- Relevant entity references.
- Small structured payload.
- Source system.

Do not copy full economy or equipment transaction data into the service history. Store references to authoritative records.

## 19. Leadership and Promotion

Leadership is an individual capability. Command assignment is a Military Unit responsibility.

The Soldier System provides:

- Leadership skill and suitability.
- Service history.
- Readiness and reliability indicators.
- Eligibility information.

The Military Unit System owns:

- Commander assignment.
- Unit hierarchy.
- Command relationships.
- Unit-level responsibilities.

Promotion rules should be configurable and may consider:

- Service experience.
- Relevant skills.
- Leadership capability.
- Training.
- Service record.
- Available positions.
- Government policy.

A promotion must not automatically create a new Person or duplicate a service profile.

## 20. Leave and Temporary Absence

Professional soldiers may be eligible for leave. Militia members may have temporary unavailability rules.

Suggested leave states:

- Requested
- Approved
- Active
- Completed
- Cancelled

Leave can affect:

- Unit availability.
- Wage policy.
- Readiness.
- Household presence.
- Personal needs.

Leave does not end service and does not remove the soldier's unit or service history. The Military Unit System determines how an absent member affects unit availability.

## 21. Death and Permanent Exit from Service

The Person/Society system remains authoritative for a person's life and death.

When a soldier dies:

1. Society records the person's death.
2. Soldier System receives the event.
3. Active service is closed.
4. Unit membership is ended.
5. Equipment custody and ownership are resolved through the Equipment System.
6. Unpaid wages or compensation are handled through Economy policy.
7. Family and inheritance processing is handled by the Family System.
8. Service history is archived and retained.

The Soldier System must never independently create a second death record or bypass the Family and Inheritance systems.

## 22. Military Unit Integration

A soldier may belong to one active military unit at a time, unless a future design explicitly supports a different membership model.

The Soldier System exposes:

- Person ID.
- Service type and status.
- Current role.
- Readiness.
- Relevant skills.
- Derived performance values.
- Equipment assignment references.
- Availability.

The Military Unit System owns the unit and membership relationship.

### 22.1 Near and distant simulation

The game uses a hybrid simulation model:

**Near simulation**
- Individual scene and visual representation.
- More frequent movement and state updates.
- Direct interactions and detailed presentation.
- Individual state remains authoritative.

**Distant simulation**
- Reduced update frequency.
- Scheduled evaluation of needs, fatigue, morale, training, and service availability.
- Individual records remain available.
- Important events are recorded with the same identity and references.

Switching between simulation levels must not create or destroy soldier identities or duplicate effects.

## 23. Events and System Communication

Use typed signals or a central event bus for cross-system communication.

Suggested events:

```text
soldier_service_started(person_id, service_type)
soldier_service_ended(person_id, service_type, reason)
soldier_role_changed(person_id, old_role_id, new_role_id)
soldier_unit_assignment_changed(person_id, old_unit_id, new_unit_id)
soldier_training_started(person_id, program_id)
soldier_training_completed(person_id, program_id)
soldier_skill_progressed(person_id, skill_id)
soldier_readiness_changed(person_id, old_state, new_state)
soldier_leave_started(person_id)
soldier_leave_completed(person_id)
soldier_died(person_id)
```

Events should carry IDs and concise data, not large duplicated objects.

### 23.1 Event processing rules

- Validate the source and target entities.
- Use unique event IDs for operations that must be idempotent.
- Record economy changes through Economy transactions.
- Record equipment changes through Equipment transactions.
- Do not let a notification event itself mutate unrelated authoritative state.
- Handle save/load and replay safely.

## 24. Godot 4 Project Structure

Suggested directory structure:

```text
Military/
├── Soldiers/
│   ├── SoldierManager.gd
│   ├── SoldierRegistry.gd
│   ├── SoldierServiceProfile.gd
│   ├── SoldierServiceManager.gd
│   ├── SoldierRecruitmentManager.gd
│   ├── SoldierMobilizationBridge.gd
│   ├── SoldierDischargeManager.gd
│   ├── SoldierRetirementManager.gd
│   ├── SoldierAvailabilityManager.gd
│   ├── SoldierPerformanceCalculator.gd
│   ├── SoldierReadinessEvaluator.gd
│   ├── SoldierHistoryManager.gd
│   ├── SoldierEventBridge.gd
│   │
│   ├── Attributes/
│   │   ├── SoldierMilitaryAttributes.gd
│   │   ├── SoldierCondition.gd
│   │   └── SoldierDerivedStats.gd
│   │
│   ├── Skills/
│   │   ├── SoldierSkillSet.gd
│   │   ├── SoldierSkillProgress.gd
│   │   ├── SkillDefinition.gd
│   │   └── SkillRegistry.gd
│   │
│   ├── Roles/
│   │   ├── SoldierRoleDefinition.gd
│   │   ├── RoleEligibilityEvaluator.gd
│   │   └── SoldierRoleManager.gd
│   │
│   ├── Training/
│   │   ├── TrainingManager.gd
│   │   ├── TrainingProgram.gd
│   │   ├── TrainingSession.gd
│   │   └── TrainingProgress.gd
│   │
│   ├── Morale/
│   │   ├── SoldierMoraleManager.gd
│   │   ├── SoldierDisciplineManager.gd
│   │   └── SoldierReadinessManager.gd
│   │
│   ├── Needs/
│   │   ├── SoldierNeedsBridge.gd
│   │   └── SoldierProvisioningBridge.gd
│   │
│   ├── Equipment/
│   │   ├── SoldierEquipmentBridge.gd
│   │   └── SoldierLoadoutReference.gd
│   │
│   ├── Service/
│   │   ├── ServiceType.gd
│   │   ├── ServiceStatus.gd
│   │   ├── ServiceTransition.gd
│   │   ├── LeaveManager.gd
│   │   └── ServiceHistoryEntry.gd
│   │
│   ├── Economy/
│   │   ├── SoldierWageManager.gd
│   │   └── MilitiaCompensationBridge.gd
│   │
│   ├── Save/
│   │   ├── SoldierSaveData.gd
│   │   └── SoldierSerializer.gd
│   │
│   └── Resources/
│       ├── Skills/
│       ├── Roles/
│       ├── TrainingPrograms/
│       └── ServicePolicies/
│
└── Units/
    └── (Owned by the separate Military Unit System)
```

The directory is a logical proposal. Avoid creating empty scripts for every listed class before their responsibilities are needed. Begin with a small set of cohesive managers and split them as implementation complexity grows.

## 25. Core Godot Data Resources

Suggested Resources:

### `SkillDefinition.gd`
Defines a skill's identity, category, progression settings, and configurable contribution.

### `SoldierRoleDefinition.gd`
Defines a role's requirements, compatible equipment tags, and eligibility rules.

### `TrainingProgram.gd`
Defines a training activity, duration, costs, targets, and completion conditions.

### `ServicePolicy.gd`
Defines recruitment, wages, militia compensation, leave, and retirement rules.

### `SoldierServiceProfile.gd`
Stores a person's current military service data and references to related records.

Use Resources for reusable definitions and serialized data classes for mutable runtime state. Avoid storing a mutable shared soldier state inside a Resource definition that is reused by many people.

## 26. Save and Load

Persist enough information to reconstruct each soldier without duplicating other systems' data.

Suggested saved data:

- `person_id`
- Service profile ID and schema version.
- Service type and status.
- Recruitment and service timestamps.
- Current role and unit references.
- Military-specific attributes.
- Skill levels and progression.
- Training session state.
- Morale, discipline, and temporary condition values.
- Leave and temporary availability state.
- Service history references or entries.
- Equipment assignment references.
- Last simulation update timestamp.

The Society, Family, Economy, Equipment, and Military Unit systems save their own authoritative data.

### 26.1 Save/load invariants

- Every soldier references an existing Person.
- Every active service profile has a valid service type and state.
- No person has multiple active service profiles.
- A unit membership reference is consistent with the Military Unit System.
- Equipment references resolve to existing equipment instances.
- Equipment ownership is not duplicated.
- Wages and compensation are not paid twice after loading.
- Training completion rewards are not applied twice.
- Service history entries are not duplicated.
- Distant simulation resumes from the saved timestamp without double-applying elapsed effects.

## 27. Performance and Simulation Scheduling

Do not update every soldier's complete simulation on every rendered frame.

Use simulation-clock scheduling:

| Process | Suggested update strategy |
|---|---|
| Visual animation | Frame-based, while visible |
| Nearby movement | Frequent physics/navigation updates |
| Distant movement | Simplified scheduled updates |
| Needs | Scheduled simulation ticks |
| Morale | Scheduled or event-driven |
| Skill progression | On training or relevant activity events |
| Wages | Economy payment schedule |
| Training | Simulation-time progress |
| Readiness | Event-driven plus periodic validation |
| Service history | Event-driven |

The exact intervals should be configurable and tested against the scale of the world.

## 28. User Interface Requirements

The player should be able to inspect a soldier without needing to understand the internal architecture.

Suggested Soldier Details Panel:

1. Identity summary.
2. Age and general status.
3. Service type and current status.
4. Military skills and experience.
5. Current role and unit.
6. Health, fatigue, morale, discipline, and readiness.
7. Equipment loadout and condition.
8. Training and progression.
9. Wage or compensation status.
10. Family and household summary, through Society references.
11. Service history.

Suggested management views:

- Soldier roster.
- Recruitment candidates.
- Militia availability.
- Training overview.
- Readiness overview.
- Service costs.
- Soldiers requiring attention.

UI panels should display authoritative data and submit validated commands to the responsible managers. UI code must not directly edit persistent simulation records.

## 29. Implementation Roadmap

### Phase 1 — Individual Soldier Foundation

- Connect soldier profiles to existing Person records.
- Implement service types and basic service states.
- Implement Soldier Registry and service lifecycle.
- Add a minimal Soldier Details Panel.
- Add save/load support.

**Acceptance criteria:**
- A person can enter and leave service without identity duplication.
- Family and household references remain intact.
- A soldier's service state survives save/load.

### Phase 2 — Attributes and Performance

- Add military-specific attributes.
- Implement derived performance calculation.
- Connect health, fatigue, and readiness.
- Read equipment condition from Equipment System.

**Acceptance criteria:**
- Performance changes when relevant attributes or equipment change.
- Derived values do not overwrite source attributes.
- Equipment data is not duplicated.

### Phase 3 — Skills, Roles, and Training

- Add SkillDefinition Resources.
- Add skill progression.
- Add role definitions and eligibility evaluation.
- Add training programs and sessions.

**Acceptance criteria:**
- Skills progress through valid activities.
- Role eligibility explains missing requirements.
- Training completion is applied exactly once.

### Phase 4 — Morale, Needs, and Economy

- Integrate needs and provisioning.
- Add morale and discipline evaluation.
- Add professional wage transactions.
- Add militia compensation policy.
- Connect service availability to civilian work and household effects.

**Acceptance criteria:**
- Service costs use the shared economy.
- Militia service affects civilian availability without deleting civilian identity.
- Compensation and wages cannot be duplicated.

### Phase 5 — Equipment and Unit Integration

- Connect individual loadouts.
- Support individual customization and templates.
- Connect role compatibility.
- Expose soldier readiness and derived values to Military Unit System.
- Add near and distant simulation modes.

**Acceptance criteria:**
- Each soldier has an independent loadout after template application.
- Equipment ownership and custody remain correct.
- Simulation-level changes preserve identity and state.

### Phase 6 — Lifecycle and Polish

- Add leave, discharge, demobilization, and retirement.
- Connect death and inheritance events.
- Expand service history.
- Add balancing tools and automated tests.

**Acceptance criteria:**
- All service transitions are validated and recorded.
- Death and inheritance remain owned by their respective systems.
- No duplicate person, service, equipment, or economic records are created.

## 30. Testing Requirements

### Identity and lifecycle

- Recruit a civilian as a professional soldier.
- Mobilize a citizen as militia.
- Demobilize the citizen and restore civilian availability.
- Verify the person retains the same ID and family relations.
- Reject a second simultaneous active service profile.

### Attributes and progression

- Change a person's relevant skill and verify derived performance.
- Change equipment condition and verify only relevant derived values.
- Complete training and verify skill progression occurs once.
- Verify role eligibility updates when requirements change.

### Economy and equipment

- Pay a professional wage and verify the ledger.
- Apply militia compensation and verify the ledger.
- Assign privately owned equipment without transferring ownership.
- Record equipment damage without creating a duplicate item.
- Verify government-owned equipment returns to government inventory when service ends.

### Simulation and persistence

- Save and load active professional soldiers.
- Save and load active militia members.
- Switch soldiers between near and distant simulation.
- Advance simulation time while paused and verify no simulation-time effects occur.
- Advance at 1x, 2x, and 3x and verify elapsed simulation time is applied consistently.
- Verify no duplicate wages, training rewards, or service history entries after loading.

## 31. Core Invariants

1. A soldier is always an existing Society Person.
2. Person identity never changes because of military service.
3. A person has at most one active service profile.
4. Professional and militia service cannot be active simultaneously.
5. Family and household data remain owned by Society systems.
6. Military skills are learned data, not copied genetic traits.
7. Equipment definitions and instances remain owned by Equipment System.
8. Equipment owner, custodian, and service assignment remain distinct.
9. All wages and compensation are real Economy transactions.
10. Military Unit System owns unit membership and command hierarchy.
11. The Soldier System does not independently process death or inheritance.
12. Near and distant simulation preserve the same soldier identity and important state.
13. All service transitions are validated and recorded.
14. Save/load must not duplicate service, economic, training, or equipment effects.

## 32. Final Architecture Decisions

| Area | Decision |
|---|---|
| Soldier identity | Existing Society Person |
| Soldier model | Individual persistent character |
| Military service model | Hybrid: Professional Army + Citizen Militia |
| Militia identity | Same civilian Person, temporarily mobilized |
| Attributes | Person attributes + military-specific attributes + temporary condition |
| Performance | Derived from person, skills, condition, equipment, and unit context |
| Skills | Learned and progressively improved |
| Roles | Flexible assignments, not fixed classes |
| Customization | Individual loadouts + group templates |
| Equipment authority | Separate Equipment System |
| Ownership | Separate from custody and service assignment |
| Morale | Dynamic and recoverable |
| Needs | Shared Society and Closed Living Economy |
| Wages | Shared Economy and transaction ledger |
| Family | Preserved through service transitions |
| Units | Separate Military Unit System |
| Simulation | Hybrid near/far simulation |
| Persistence | Stable IDs, references, versioned save data |

## 33. Relationship to Other Military Documents

This document defines the individual soldier.

It should be used together with:

- `Medieval_Dominion_Military_Equipment_Production_System.md` — equipment definitions, production, customization, durability, repair, recovery, and salvage.
- The future `Medieval_Dominion_Military_Unit_System.md` — unit organization, membership, command, and unit-level management.
- `Medieval_Dominion_Society_System.md` — Person identity, population, occupations, and social relationships.
- `Medieval_Dominion_Family_and_Generational_System.md` — family, household relationships, children, and inheritance.
- `Medieval_Dominion_Closed_Living_Economy.md` — household needs, personal possessions, and daily life.
- `Medieval_Dominion_Resource_Economy.md` — resources, production, markets, and economic transactions.
- `Medieval_Dominion_Challenge_System.md` — simulation events and challenge integration.

The Soldier System must remain a focused service and character layer. It should coordinate with these systems through references, events, and validated commands rather than absorbing their responsibilities.
