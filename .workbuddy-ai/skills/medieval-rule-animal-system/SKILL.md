---
name: medieval-rule-animal-system
description: "Animal System rules for Medieval Dominion. Load when implementing or changing animal identity, species definitions, life cycle, reproduction, health, needs, behavior/AI, threats, hunting, taming, domestication, products, habitat capacity, or active/background population simulation."
agent_created: true
---

# Rule: Animal System

**Source of truth:** `docs/rules/Medieval_Dominion_Animal_System.md`. Read it for species roster, profiles, state machines, and Godot project structure. Never edit `docs/` without asking the user explicitly.

## Core design decisions

Every represented animal has persistent identity and individual data — including domesticated animals. Wildlife can reproduce off-camera; distant areas use population-level simulation for performance; identity is preserved across active/background transitions. Eligible wild species can attack workers and domesticated animals under species- and situation-specific conditions. Hunting is the initial player-facing interaction; taming, domestication, husbandry, products and work are supported by the architecture.

## Technical invariants (always hold)

1. An animal ID identifies exactly one animal record.
2. An animal cannot be both alive and dead.
3. A birth event creates exactly one offspring record per offspring; pregnancy cannot produce duplicate birth events.
4. An animal belongs to at most one active group at a time (unless explicitly extended).
5. Individual identity is preserved across active/background simulation transitions; population totals are reconciled during promotion and demotion.
6. An animal has at most one current owner (unless shared ownership is explicitly implemented); ownership and custody are separate concepts.
7. Hunting yields and domestic products are recorded through Resource Economy.
8. The Animal System does not own or duplicate terrain, water, vegetation or climate data.
9. All biological time calculations use the game's simulation clock and respect pause and time-scale settings.

## Implementation constraints

Data fields include `animal_id`, `species_id`, `sex`, `birth_time`, `age`, `life_stage`, `parent_ids`, `group_id`, `owner_id`, `name`. Species definitions are Godot `Resource` assets, not embedded behavior scripts. Use stable IDs and versioned serialization; a save/load cycle must not duplicate births, repeat resource yields, or reset population changes. Events carry stable identifiers and minimal data — systems query the owning manager rather than duplicating records.
