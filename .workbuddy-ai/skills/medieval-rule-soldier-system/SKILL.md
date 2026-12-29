---
name: medieval-rule-soldier-system
description: "Soldier System rules for Medieval Dominion. Load when implementing or changing soldier identity, service profiles, professional army vs citizen militia, lifecycle, attributes, performance model, skills, roles, training, morale, needs, wages, equipment integration, health, promotion, or service history."
agent_created: true
---

# Rule: Soldier System

**Source of truth:** `docs/rules/Medieval_Dominion_Soldier_System.md`. Read it for formulas, service policies, and Godot structure. Never edit `docs/` without asking the user explicitly.

## Identity invariants

- Every soldier references **exactly one existing Society Person**; `person_id` is globally unique and never changes.
- **Do not create a second person record** when a citizen joins the militia or becomes a professional soldier.
- A person cannot have two active Soldier Service Profiles, and cannot be an active professional soldier and an active militia member at the same time.
- Service transitions never duplicate or replace family relationships; civilian occupation and household membership are preserved when temporarily mobilized, subject to recorded availability and economic effects.

## Core invariants (14)

1. A soldier is always an existing Society Person; identity never changes due to military service.
2. At most one active service profile; professional and militia service cannot both be active.
3. Family and household data remain owned by Society systems.
4. Military skills are learned data, not copied genetic traits.
5. Equipment definitions and instances remain owned by the Equipment System; owner, custodian and service assignment remain distinct.
6. All wages and compensation are real Economy transactions.
7. Military Unit System owns unit membership and command hierarchy.
8. The Soldier System does not independently process death or inheritance.
9. Near and distant simulation preserve the same soldier identity and important state.
10. All service transitions are validated and recorded.
11. Save/load must not duplicate service, economic, training or equipment effects; unit and equipment references must resolve; wages, training rewards and service history entries are not applied twice; distant simulation resumes from saved timestamp without double-applying elapsed effects.

Coordinate with other systems through references, events and validated commands rather than absorbing their responsibilities.
