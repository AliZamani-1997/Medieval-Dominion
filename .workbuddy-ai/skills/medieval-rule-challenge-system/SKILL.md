---
name: medieval-rule-challenge-system
description: "Challenge System rules for Medieval Dominion. Load when implementing or changing sandbox challenges, simulation and random events, challenge instances and severity, dependency chains, player responses, configurable failure, difficulty profiles, UI notifications, or challenge save/load."
agent_created: true
---

# Rule: Challenge System

**Source of truth:** `docs/rules/Medieval_Dominion_Challenge_System.md`. Read it for categories, severity, difficulty profiles, and architecture. Never edit `docs/` without asking the user explicitly.

## Final design decisions

Sandbox game model (no mandatory missions or predefined progression). Hybrid event model: Simulation Events plus Random Events. Configurable failure model (player configures which conditions can cause game over; Game Over can be disabled). Godot 4.x, GDScript, modular, data-driven, event-driven.

Challenges emerge from actual world state; the Challenge System detects, organizes, tracks, presents and coordinates challenges but **does not own the simulation logic** of economy, society, climate, geography, animals, production or military systems. Each domain system owns its own rules and state.

## Data invariants (always hold)

1. Every challenge instance has a unique identifier.
2. One event is not registered twice as the same occurrence; an economic or simulation effect is not applied twice.
3. A resolved challenge does not become active again unless a new valid occurrence creates a new instance.
4. Loading a save does not recreate already processed events; pending events process exactly once according to saved status.
5. Random generator state and seed information must be recoverable.
6. A challenge never directly modifies another system's private data.
7. Failure state after loading is consistent with the saved world state.
8. Save schema versions support controlled migration.

## Acceptance requirements

Dependency chains cannot create infinite loops; random events only fire when eligibility conditions are satisfied; severity changes with world conditions; players have meaningful responses; some challenges can recover automatically through simulation; failure categories are configurable independently; pause and time scaling are respected; save/load restores state without duplicating effects.
