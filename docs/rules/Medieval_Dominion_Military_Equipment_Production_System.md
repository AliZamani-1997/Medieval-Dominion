# Medieval Dominion — Military Equipment Production System

**Document Type:** Technical Design Specification  
**Project:** Medieval Dominion  
**Engine:** Godot 4.x  
**Implementation Language:** GDScript  
**Status:** Architecture Decision — Approved  
**Production Model:** Full Production System  
**Equipment Customization:** Hybrid (individual loadouts + reusable templates)  
**Related Systems:** Military, Society, Economy, Resource Economy, Closed Living Economy, Construction, Market, Challenges, Save System

---

## 1. Purpose and Design Goals

The Military Equipment Production System defines how military equipment is designed, produced, purchased, assigned, maintained, repaired, recovered, recycled, and accounted for throughout the game.

The system follows a **Full Production System** model: equipment can be manufactured through the settlement's own production chains. The player manages the industrial capacity, workforce, materials, workshops, inventories, and economic costs required to supply the military.

Equipment is not a permanent abstract stat. Each physical item has an identity, quality, condition, durability, ownership, custody, location, and history.

### Primary goals

- Allow the player to customize every professional soldier individually.
- Support reusable equipment templates for efficient group management.
- Allow citizens to purchase and own personal equipment.
- Make equipment condition and durability change over time.
- Connect military equipment to the settlement's production economy.
- Support repair, maintenance, salvage, and battlefield recovery.
- Preserve ownership and inventory consistency across all systems.
- Ensure equipment affects a soldier's calculated attributes and readiness.
- Keep the system data-driven and extensible.

### Non-goals

- Equipment definitions must not hard-code a soldier class.
- Equipment must not create a separate person or duplicate a soldier's identity.
- The production system must not generate materials or money without a recorded transaction.
- Recovered equipment must not be duplicated in its previous inventory.
- The initial implementation does not require detailed real-world weapon operation or tactical modelling.

---

## 2. Core Architecture

The Equipment System is a shared subsystem used by the Professional Army and Citizen Militia.

```text
                         Equipment System
                                |
          +---------------------+---------------------+
          |                     |                     |
     Definitions          Customization          Item Lifecycle
          |                     |                     |
   Equipment Database    Templates / Loadouts   Durability / Repair
          |                     |                     |
          +---------------------+---------------------+
                                |
                       Equipment Instances
                                |
             +------------------+------------------+
             |                  |                  |
          Production         Ownership           Recovery
             |                  |                  |
       Workshops / Jobs    Inventory / Custody   Inspection / Salvage
             |                  |                  |
             +------------------+------------------+
                                |
                    Economy and Military Systems
```

### Architectural principles

1. `EquipmentDefinition` describes a type of item.
2. `EquipmentInstance` represents one physical item.
3. `EquipmentLoadout` describes the equipment assigned to one person.
4. `EquipmentTemplate` is a reusable starting configuration.
5. Production creates physical instances; it does not directly modify a soldier's attributes.
6. The attribute calculation layer reads the soldier's current equipment and condition.
7. Ownership and custody are separate concepts.
8. All economic changes are recorded through the Economy and Inventory systems.

---

## 3. Equipment Definitions and Instances

### 3.1 EquipmentDefinition

A definition is a reusable Godot `Resource` describing an item type.

Suggested fields:

```text
EquipmentDefinition
├── definition_id
├── display_name
├── category
├── compatible_slots[]
├── base_attributes
├── base_material_costs[]
├── production_recipe_id
├── base_production_time
├── base_market_value
├── base_durability
├── repair_profile_id
├── salvage_profile_id
├── weight
├── quality_rules
└── visual_asset
```

Definitions are immutable during normal gameplay. Balance changes should be made in the source Resource or through versioned game data.

### 3.2 EquipmentInstance

Every manufactured or acquired physical item receives a unique instance ID.

```text
EquipmentInstance
├── instance_id
├── definition_id
├── quality
├── current_durability
├── maximum_durability
├── condition
├── owner_type
├── owner_id
├── custodian_person_id
├── inventory_id
├── production_batch_id
├── acquired_at
├── repair_history[]
└── item_status
```

Two items created from the same definition are separate instances. They may have different quality, condition, ownership, and history.

### 3.3 Equipment categories and slots

Categories and slots must be data-driven. The initial game may include:

- Head protection
- Body protection
- Hand and arm equipment
- Leg protection
- Footwear
- Primary equipment slot
- Secondary equipment slot
- Accessories
- Uniform and identification items

The slot system must support future categories without requiring changes to the core equipment manager.

---

## 4. Hybrid Equipment Customization

The player can configure equipment in two complementary ways.

### 4.1 Individual customization

Each professional soldier has an independent loadout. The player can inspect and change the equipment assigned to that person.

### 4.2 Equipment templates

The player can create reusable templates for common equipment configurations.

Examples:

- Standard Issue
- Heavy Protection
- Light Equipment
- Mounted Service
- Guard Service

These are editable templates, not fixed soldier classes.

### 4.3 Applying a template

```text
Select Template
      |
      v
Validate Compatibility
      |
      v
Check Available Inventory
      |
      v
Create Individual Loadout
      |
      v
Assign Available Instances
      |
      v
Allow Individual Overrides
```

Applying a template must not overwrite existing personal loadouts silently. The player must be able to preview the changes and confirm them.

A template defines the desired configuration; it does not create equipment. Assignment can only use available physical instances.

### 4.4 Loadout data

```text
EquipmentLoadout
├── loadout_id
├── person_id
├── source_template_id
├── assigned_instances[]
├── missing_slots[]
├── validation_state
└── last_modified
```

The loadout references equipment instances. It must not contain duplicate copies of item data.

---

## 5. Equipment-Driven Soldier Attributes

Soldiers do not receive a fixed combat class with predetermined statistics. Their effective attributes are calculated from their personal characteristics, skills, training, current condition, and assigned equipment.

High-level attribute groups may include:

- Protection
- Mobility
- Equipment quality
- Equipment readiness
- Role proficiency
- General readiness

The exact attribute model and balance values should be configurable.

### Calculation flow

```text
Person Attributes and Skills
             +
Training and Experience
             +
Assigned Equipment
             +
Equipment Quality and Condition
             +
Health, Fatigue, and Morale
             |
             v
     Effective Soldier Attributes
             |
             v
       Group Readiness
```

A summary `Power` value may be displayed in the UI, but it must not replace the underlying attribute data. The simulation should retain separate values so that different equipment configurations remain meaningfully distinguishable.

### Calculation requirements

- Recalculate when equipment is assigned, removed, repaired, or damaged.
- Recalculate when relevant person attributes or condition change.
- Avoid recalculating every frame.
- Cache results and invalidate the cache when a dependency changes.
- Keep formulas configurable through Resources or balance data.

---

## 6. Full Production System

All supported military equipment can be manufactured through the settlement's production economy.

Production uses the same core systems as other goods. Military production must not create a separate economy or bypass resource ownership rules.

### 6.1 Production chain

```text
Natural Resources
       |
       v
Resource Extraction
       |
       v
Raw Material Inventory
       |
       v
Material Processing
       |
       v
Processed Material Inventory
       |
       v
Workshop Production
       |
       v
Quality Evaluation
       |
       v
Equipment Instance Creation
       |
       v
Storage / Market / Military Assignment
```

The exact production recipes are defined as data. This document does not prescribe real-world manufacturing procedures.

### 6.2 Production facilities

The initial production architecture may support configurable workshop categories such as:

- Metalworking workshop
- Woodworking workshop
- Leatherworking workshop
- Textile workshop
- General repair workshop
- Equipment storage facility

These are gameplay production categories. Their recipes, workforce requirements, capacities, and construction requirements are defined separately.

### 6.3 ProductionRecipe

Each recipe is a Godot `Resource` or equivalent data definition.

```text
ProductionRecipe
├── recipe_id
├── output_definition_id
├── input_resources[]
├── required_workshop_type
├── required_worker_role
├── base_duration
├── skill_requirements
├── quality_profile_id
├── byproducts[]
└── recipe_version
```

A recipe consumes inputs only when the production job is committed according to the Economy and Inventory transaction rules.

### 6.4 ProductionJob

```text
ProductionJob
├── job_id
├── recipe_id
├── workshop_id
├── assigned_workers[]
├── input_reservations[]
├── progress
├── status
├── output_batch_id
├── created_at
└── completed_at
```

Suggested statuses:

- Queued
- WaitingForMaterials
- WaitingForWorkers
- InProgress
- Paused
- Completed
- Cancelled
- Failed

### 6.5 Production quality

Finished items may vary in quality based on configurable production factors, such as:

- Input material quality
- Worker proficiency
- Workshop capability
- Production conditions
- Recipe-specific quality rules

Quality must be distinct from current condition. A high-quality item can become worn, and a lower-quality item can be in excellent current condition.

---

## 7. Market and Citizen-Owned Equipment

Citizens can buy personal equipment using their own household or personal funds.

The Market System lists available items and executes actual transactions. Buying an item creates or transfers ownership; it does not create free inventory.

### Citizen equipment lifecycle

```text
Citizen Earns Income
        |
        v
Market Purchase
        |
        v
Ownership Transfer
        |
        v
Personal Inventory
        |
        +----> Personal Use
        |
        +----> Eligible for Militia Service
```

### Ownership and custody

- `Ownership` identifies the legal owner.
- `Custody` identifies who currently carries or stores the item.
- A citizen remains the owner of privately purchased equipment during militia service unless a separate, explicit transaction changes ownership.
- Government-owned professional equipment remains government property when assigned to a soldier.

All transfers must be recorded in the relevant inventory and transaction ledgers.

---

## 8. Durability and Wear

Every equipment instance has current and maximum durability.

```text
EquipmentDurability
├── current_value
├── maximum_value
├── wear_rate_profile
├── last_update_time
└── condition_state
```

Durability can decrease through configurable simulation events, including:

- Normal passage of time, where appropriate
- Routine use
- General military activity
- Environmental exposure
- Damage represented by the combat simulation
- Inadequate storage or maintenance

The system should use event-driven or scheduled updates rather than per-frame durability calculations.

### 8.1 Condition bands

Suggested initial bands:

| Durability | Condition |
|---:|---|
| 90–100% | Excellent |
| 70–89% | Good |
| 40–69% | Worn |
| 15–39% | Damaged |
| 1–14% | Critical |
| 0% | Broken |

These are initial balance values and must remain configurable.

A broken item is not automatically deleted. It may remain repairable or be eligible for salvage, depending on its definition and condition.

### 8.2 Quality versus condition

These concepts must never be merged:

- **Quality:** intrinsic item quality established through production or acquisition.
- **Condition:** current physical state.
- **Durability:** numeric representation of remaining usable condition.

---

## 9. Repair and Maintenance

Repair is a production-related service that consumes materials, workforce time, and economic resources.

### RepairOrder

```text
RepairOrder
├── repair_id
├── equipment_instance_id
├── owner_id
├── repair_location_id
├── required_materials[]
├── repair_cost
├── repair_duration
├── durability_before
├── durability_after
└── status
```

Suggested statuses:

- Requested
- WaitingForMaterials
- Queued
- InProgress
- Completed
- Cancelled
- Unrepairable

### Repair rules

- Repair consumes actual materials.
- Repair consumes time and may require a qualified worker.
- Repair has an economic cost.
- Repair does not necessarily restore an item to its original maximum durability.
- Repeated repairs may reduce the maximum durability according to a configurable repair profile.
- Every repair is recorded in the item's history.
- A repair job cannot operate on an item that is simultaneously assigned elsewhere.

---

## 10. Battlefield Equipment Recovery

After a simulated military encounter, the game may create a recovery opportunity for eligible equipment.

This is an abstract post-encounter game system. It does not require detailed modelling of real-world battlefield procedures.

### Recovery flow

```text
Encounter Completed
        |
        v
Recovery Opportunity Generated
        |
        v
Eligible Items Evaluated
        |
        v
Recovered Equipment Registry
        |
        v
Inspection
        |
        +--------------------+
        |                    |
        v                    v
   Repair Required       Usable
        |                    |
        v                    v
   Repair Queue          Storage
        |                    |
        +---------+----------+
                  |
                  v
           Inventory / Reuse
```

### Recovery statuses

- Recoverable
- Recovered
- AwaitingInspection
- NeedsRepair
- ReadyForStorage
- SalvageOnly
- Unrecoverable

Not every item is guaranteed to be recovered. The game's abstract recovery rules may consider encounter outcomes, item condition, and configurable recovery modifiers.

### 10.1 Recovery ownership

Recovered items must receive an explicit ownership decision.

Recommended initial policy:

- Recovered enemy military equipment enters a government recovery inventory after being registered.
- Privately owned equipment belonging to the player's own citizens retains its ownership unless an explicit transaction changes it.
- Government equipment remains government-owned.
- Items with unresolved ownership remain in a temporary recovery state until processed.

### 10.2 No duplication invariant

When an item is recovered:

1. Remove it from its previous active inventory or ownership location as appropriate.
2. Change its custody and inventory location.
3. Preserve its unique instance ID.
4. Record the recovery event.
5. Never create a second instance for the same physical item.

---

## 11. Salvage and Material Recovery

Items that cannot or should not be repaired may be processed through salvage recipes.

Salvage converts an equipment instance into defined material outputs, subject to the recipe's configured yield and condition rules.

Example abstract outputs:

- Metal components
- Wood components
- Leather material
- Textile material
- Other reusable production inputs

Salvage must:

- Consume or retire the original equipment instance.
- Create only the recipe-defined output quantities.
- Record input and output transactions.
- Preserve a history record linking the outputs to the original item.
- Prevent the same item from being salvaged more than once.

Salvage is not guaranteed to recover the full material value of the original item.

---

## 12. Military and Economic Integration

| System | Responsibility |
|---|---|
| Society | Person identity, skills, household, personal needs |
| Professional Army | Government equipment assignment and military service |
| Citizen Militia | Citizen-owned equipment and service eligibility |
| Economy | Payments, production costs, repair costs, compensation |
| Resource Economy | Raw and processed production inputs |
| Market | Citizen purchases and equipment sales |
| Construction | Workshops, storage buildings, repair facilities |
| Combat Simulation | Abstract condition changes and encounter outcomes |
| Challenges | Shortages, production disruptions, maintenance pressure |
| Save System | Persistent equipment and production state |

### 12.1 Militia service valuation

A citizen's service cost may include configurable components:

- Service compensation
- Temporary use or wear compensation, where applicable
- Maintenance cost
- Supply cost
- Skill or training premium

The equipment's original purchase price must not automatically equal its service compensation. Valuation should consider current condition, service duration, and the agreed compensation model.

The game must not silently transfer ownership of private equipment to the government.

### 12.2 Economic ledger requirements

Record all relevant events:

- Material extraction and processing
- Production input consumption
- Production output creation
- Market purchases and sales
- Equipment assignment and return
- Repair material consumption
- Repair service costs
- Recovery transfers
- Salvage input and output
- Militia service compensation

Internal transfers must not create money or goods. External trade may affect the economy only through explicitly recorded trade transactions.

---

## 13. Godot 4 Project Structure

Suggested implementation structure:

```text
Military/
└── Equipment/
    ├── EquipmentManager.gd
    ├── EquipmentDatabase.gd
    │
    ├── Core/
    │   ├── EquipmentDefinition.gd
    │   ├── EquipmentInstance.gd
    │   ├── EquipmentCategory.gd
    │   ├── EquipmentSlot.gd
    │   └── EquipmentCondition.gd
    │
    ├── Customization/
    │   ├── EquipmentLoadout.gd
    │   ├── EquipmentTemplate.gd
    │   ├── LoadoutManager.gd
    │   └── LoadoutValidator.gd
    │
    ├── Production/
    │   ├── EquipmentProductionManager.gd
    │   ├── ProductionRecipe.gd
    │   ├── ProductionJob.gd
    │   ├── ProductionQueue.gd
    │   └── ProductionQualityEvaluator.gd
    │
    ├── Durability/
    │   ├── DurabilityManager.gd
    │   ├── WearCalculator.gd
    │   └── ConditionEvaluator.gd
    │
    ├── Repair/
    │   ├── RepairManager.gd
    │   ├── RepairOrder.gd
    │   └── RepairCalculator.gd
    │
    ├── Recovery/
    │   ├── EquipmentRecoveryManager.gd
    │   ├── RecoveryEvaluator.gd
    │   ├── RecoveredEquipmentRegistry.gd
    │   └── RecoveryProcessor.gd
    │
    ├── Salvage/
    │   ├── SalvageManager.gd
    │   └── SalvageRecipe.gd
    │
    ├── Ownership/
    │   ├── EquipmentOwnershipManager.gd
    │   ├── EquipmentCustodyManager.gd
    │   └── EquipmentTransferManager.gd
    │
    ├── Attributes/
    │   ├── EquipmentAttributeCalculator.gd
    │   └── EffectiveStatsCalculator.gd
    │
    ├── UI/
    │   ├── EquipmentInventoryPanel.gd
    │   ├── SoldierLoadoutPanel.gd
    │   ├── EquipmentTemplateEditor.gd
    │   ├── ProductionManagementPanel.gd
    │   ├── RepairManagementPanel.gd
    │   └── RecoveryManagementPanel.gd
    │
    └── Resources/
        ├── EquipmentDefinitions/
        ├── EquipmentTemplates/
        ├── ProductionRecipes/
        ├── QualityProfiles/
        ├── RepairProfiles/
        └── SalvageRecipes/
```

This structure is a subsystem proposal. Shared inventory, transaction, time, and person services should remain owned by their respective project domains rather than being duplicated under `Military/Equipment`.

---

## 14. Save and Load Requirements

The save system must preserve:

- Equipment definitions/version references
- All equipment instance IDs
- Current and maximum durability
- Quality and condition
- Ownership and custody
- Inventory location
- Soldier loadout assignments
- Template definitions and revisions
- Production jobs and progress
- Reserved production inputs
- Repair jobs and progress
- Recovery records
- Salvage history
- Relevant transaction references

### Save/load invariants

1. Every equipment instance ID is unique.
2. Each physical item exists in exactly one active inventory or custody location.
3. A loadout references valid equipment instances.
4. An assigned item cannot also be available in storage.
5. Completed production jobs cannot create their output twice after loading.
6. Completed repairs cannot be applied twice.
7. Recovered equipment cannot remain duplicated in its former inventory.
8. Salvaged equipment cannot be salvaged again.
9. Ownership and custody remain distinct.
10. Paused simulation time does not advance production, wear, or repair progress.

---

## 15. Performance and Simulation Scheduling

The system should avoid per-frame processing for economic and durability calculations.

Recommended approach:

- Use the simulation clock for production, repair, and wear updates.
- Process production queues on scheduled simulation ticks.
- Recalculate soldier attributes only when relevant dependencies change.
- Batch inventory queries where practical.
- Keep equipment instances as data objects; only create visual scenes when needed.
- Use stable IDs and indexed registries for lookups.
- Keep distant or inactive military entities logically simulated without requiring full scene processing.

All scheduled systems must respect pause and the game's 1x, 2x, and 3x time controls.

---

## 16. Implementation Roadmap

### Phase 1 — Equipment Core

- Create equipment definitions and instances.
- Implement unique instance IDs.
- Implement categories, slots, ownership, and custody.
- Add inventory integration.

**Deliverable:** Physical equipment can be created, stored, transferred, and inspected.

### Phase 2 — Customization

- Implement individual loadouts.
- Implement reusable templates.
- Add compatibility validation.
- Add safe template application and individual overrides.

**Deliverable:** Professional soldiers can be equipped individually or from templates.

### Phase 3 — Attribute Integration

- Implement equipment attribute calculation.
- Connect quality and condition to effective attributes.
- Connect soldier attributes to group readiness.

**Deliverable:** Equipment configuration has a measurable effect on the game's military simulation.

### Phase 4 — Full Production

- Implement production recipes and jobs.
- Connect workshops and workers.
- Reserve and consume inputs correctly.
- Create equipment instances on successful completion.
- Add production quality evaluation.

**Deliverable:** The settlement can manufacture supported military equipment through its economy.

### Phase 5 — Durability and Repair

- Implement scheduled wear.
- Implement condition evaluation.
- Implement repair orders and material consumption.
- Preserve repair history and maximum durability rules.

**Deliverable:** Equipment deteriorates and can be maintained or repaired.

### Phase 6 — Citizen Equipment and Militia Integration

- Allow citizens to buy personal equipment.
- Track private ownership and custody.
- Validate militia equipment availability.
- Implement transparent service valuation and compensation.

**Deliverable:** Citizen-owned equipment can be used during militia service without accidental ownership transfer.

### Phase 7 — Recovery and Salvage

- Add post-encounter recovery records.
- Implement inspection and inventory transfer.
- Add repair-or-store decisions.
- Implement salvage recipes and transaction history.

**Deliverable:** Eligible equipment can return to the economy after encounters or be converted into reusable materials.

### Phase 8 — UI, Save, and QA

- Complete equipment and production panels.
- Implement serialization and migration.
- Add duplication and transaction consistency tests.
- Profile large inventories and production queues.

**Deliverable:** The subsystem is ready for integration into the broader Military System.

---

## 17. Acceptance Criteria

The system is considered ready for initial integration when:

- [ ] Equipment definitions are data-driven.
- [ ] Each physical item has a unique instance ID.
- [ ] Soldiers can have independent loadouts.
- [ ] Templates can be created, applied, and customized safely.
- [ ] Template application does not duplicate or overwrite equipment silently.
- [ ] Effective attributes respond to equipment and condition changes.
- [ ] Equipment can be produced through workshop jobs.
- [ ] Production consumes real inventory inputs.
- [ ] Production outputs are created exactly once.
- [ ] Citizens can purchase and own personal equipment.
- [ ] Ownership and custody are tracked separately.
- [ ] Durability changes through scheduled simulation updates.
- [ ] Repair consumes materials and records costs.
- [ ] Recovered equipment is not duplicated.
- [ ] Salvage consumes the original item and records outputs.
- [ ] Save/load preserves all item and job states.
- [ ] Pause and time scaling are respected.
- [ ] Transaction and inventory invariants pass automated tests.

---

## 18. Final Architecture Decisions

The following decisions are approved for Medieval Dominion:

| Area | Decision |
|---|---|
| Equipment model | Physical, individually tracked equipment instances |
| Soldier customization | Hybrid: individual loadouts and reusable templates |
| Soldier attributes | Equipment-driven and condition-aware |
| Production | Full Production System |
| Citizen equipment | Citizens can purchase and own personal equipment |
| Equipment durability | Equipment deteriorates over time and through use |
| Repair | Dedicated repair and maintenance system |
| Battlefield recovery | Eligible equipment can be recovered after encounters |
| Salvage | Unusable equipment can produce configured material outputs |
| Ownership | Ownership and custody are separate |
| Economy | All production, purchases, repairs, transfers, and salvage are ledgered |
| Data architecture | Godot Resources and data-driven definitions |
| Simulation | Scheduled and event-driven, respecting game time controls |

**Core design principle:** Military equipment is part of the living economy of Medieval Dominion. It is produced, purchased, assigned, used, worn, repaired, recovered, stored, traded, or recycled. Every physical item has a traceable lifecycle and every economic change is accounted for.
