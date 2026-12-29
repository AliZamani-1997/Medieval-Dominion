---
name: medieval-rule-society-system
description: "Society System rules for Medieval Dominion. Load when implementing or changing people, attributes, inheritance, families, jobs, output formulas, wages, taxes, loans, household satisfaction, season cycle, or PersonData/Worker architecture. Preserves the rule that a person is data and Worker is only their body."
agent_created: true
---

# Rule: Society System

**Source of truth:** `docs/rules/Medieval_Dominion_Society_System.md`. Read it for full formulas, starting values, and season tables. Never edit `docs/` without asking the user explicitly.

## Core rules

- Village starts with **four couples** (eight founders) with random attributes.
- People are men, women and children, each with unique attributes affecting work and passing to later generations.
- Every family needs a house; the player moves a man and a woman in so they can have children.
- The player decides who is suited to which job.
- Each family keeps its own income and pays its own living costs (government wage or profit from selling what it produces).
- The player is the government: taxes sales, owns natural resources and charges for their use, can lend money and take it back at any time.
- Core tension: what is good for the treasury is not always good for the families.

## Architecture invariants

- **A person is data; a `Worker` node is only their body.** Children and people indoors need no `CharacterBody3D`.
- Static definitions such as jobs are `Resource` files; runtime state (people, households) lives in `RefCounted` objects saved as plain dictionaries, never loaded resource files as mutable saves.
- `Worker` holds `person_id`; walking speed = base x (0.8 + Speed / 250).
- Move all money through one function `transfer(from, to, amount, reason)` and log each call; store amounts as integers (hundredths of a coin).
- Born-with attributes: strength, speed, technical, intellect, resilience. Inheritance uses `lerpf(father, mother, rng.randf())`, `50 + 0.9*(mix-50) + rng.randfn(0,10)`, clamped 1–100.
- Age factor: under 14 = 0.0; 14–17 = 0.5; 18–54 = 1.0; 55+ = 0.7. Religiousness >= 70 multiplies output by 0.95 (holy days); pregnancy multiplies by 0.5.
- Key layout: `scripts/society/` (`person_data.gd`, `household_data.gd`, `job_definition.gd`, `population_manager.gd`, `society_rules.gd`), `scripts/economy/` (`treasury.gd`, `market.gd`), `resources/jobs/`.

## Required early tests

Total coins change only when the trader is involved; no close relatives share a household; nobody under 18 has a partner; the first-year table reproduces.
