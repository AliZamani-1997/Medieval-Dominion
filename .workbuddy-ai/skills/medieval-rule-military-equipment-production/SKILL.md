---
name: medieval-rule-military-equipment-production
description: "Military Equipment Production System rules for Medieval Dominion. Load when implementing or changing equipment definitions/instances, customization and templates, attribute effects, workshop production, citizen ownership, durability, repair, battlefield recovery, salvage, or economic integration."
agent_created: true
---

# Rule: Military Equipment Production

**Source of truth:** `docs/rules/Medieval_Dominion_Military_Equipment_Production_System.md`. Read it for categories, recipes, condition bands, and project structure. Never edit `docs/` without asking the user explicitly.

## Non-goals and hard constraints

- Equipment definitions never hard-code a soldier class.
- Equipment never creates a separate person or duplicates a soldier's identity.
- Production never generates materials or money without a recorded transaction.
- Recovered equipment is never duplicated in its previous inventory.
- Detailed real-world weapon operation and tactical modelling are out of scope for the initial implementation.

## No-duplication invariant (recovery)

On recovery: remove item from previous active inventory/ownership location, change custody and inventory location, **preserve its unique instance ID**, record the recovery event, and never create a second instance for the same physical item.

## Save/load invariants (10)

1. Every equipment instance ID is unique.
2. Each physical item exists in exactly one active inventory or custody location.
3. A loadout references valid equipment instances; an assigned item cannot also be in storage.
4. Completed production jobs cannot create output twice after loading; completed repairs cannot be applied twice.
5. Recovered equipment cannot remain duplicated in its former inventory; salvaged equipment cannot be salvaged again.
6. Ownership and custody remain distinct.
7. Paused simulation time does not advance production, wear or repair progress.

Definitions are data-driven (`EquipmentDefinition`), each physical item has a unique `EquipmentInstance` ID, templates never silently duplicate or overwrite equipment, production consumes real inventory inputs, and repair/salvage consume materials and record costs. All money and inventory transfers follow `docs/rules/Medieval_Dominion_Closed_Living_Economy.md`.
