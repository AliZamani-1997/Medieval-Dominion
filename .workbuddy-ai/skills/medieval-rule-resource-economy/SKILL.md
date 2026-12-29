---
name: medieval-rule-resource-economy
description: "Resource Economy rules for Medieval Dominion. Load when defining or changing resources, recipes, production chains, resource IDs, buildings that reference recipes, ownership separation, or MVP content scope."
agent_created: true
---

# Rule: Resource Economy

**Source of truth:** `docs/rules/Medieval_Dominion_Resource_Economy.md`. Read it for resource tables, recipe details, and production chains. Never edit `docs/` without asking the user explicitly.

## Design rules (must hold)

1. Every resource has a unique, stable ID (UPPER_SNAKE_CASE, e.g. `WHEAT`, `LOG`, `BARLEY`).
2. Production recipes define inputs and outputs explicitly.
3. Buildings reference recipes through data, not duplicated hard-coded logic.
4. Resource ownership is tracked separately for households and government.
5. Household inventories and government storage remain separate.
6. Perishable resources spoil only if the relevant storage and time systems are implemented.
7. Tool durability and productivity effects come after the basic production loop works.
8. Animal feed requirements and animal outputs are configurable by species.
9. Recipe quantities and market prices are balance data, not fixed assumptions.
10. Keep the initial MVP small; add proposed resources incrementally.

## Ownership baseline

- Natural resources (land, forest, quarry, mines) are government-owned; household products are household-owned; public resources are government-owned.
- Separate financial accounts: `government_treasury` and `external_trade_account` / household money, never a shared village wallet.
- If a resource or mechanic is not included in the accepted design docs, treat it as a proposal until explicitly accepted.
