---
name: medieval-rule-closed-living-economy
description: "Closed Living Economy, daily life, and quality-of-life rules for Medieval Dominion. Load when implementing or changing money transfers, accounts, inventory, ownership vs custody, meals, clothing, tools, markets, production accounting, living standards, satisfaction, or daily/seasonal simulation."
agent_created: true
---

# Rule: Closed Living Economy

**Source of truth:** `docs/rules/Medieval_Dominion_Closed_Living_Economy.md`. Read it for full item definitions, budgets, and production chain examples. Never edit `docs/` without asking the user explicitly.

## Core principles

People are individuals; households are economic units; ownership and custody are different; all goods have provenance; all money has an account (no shared village wallet); markets are finite; needs have priorities (survival/work before comfort/luxury); quality of life is multidimensional; daily routines and seasonal accounting coexist; simulation detail is scalable (nearby detailed, distant aggregated).

## Final design decisions (17)

Closed economy (internal transactions create neither money nor goods; external trade explicit, limited, recorded). Household as economic unit with pooled income and optional personal spending money. Personal inventory for carried food, worn clothing and belongings. Household inventory for reserves, fuel, furniture, equipment and spare goods. Assignment of household-owned tools/clothing does not transfer ownership. Meals at home plus packed food for members working away. Clothing worn with condition and durability; jobs define required/optional equipment, missing tools reduce or prevent work; future military equipment reuses the same item/ownership/custody/durability model. Durable goods are bought, installed, maintained. Purchases follow need priority, budget, stock, quality, distance, reserve targets. No invisible unlimited buyer. Living standard based on sustained access to essentials, housing, clothing, equipment and comfort, not cash alone. Satisfaction from actual needs, conditions, relationships and expectations. Two simulation scales without double-counting. Data-driven Godot Resources for definitions, separate mutable runtime state. All money and goods changes auditable and covered by automated invariants.

## Essential invariants (test continuously)

**Currency:** internal purchases transfer money, never create it; total currency changes only through explicitly recorded external/monetary-policy events; no negative account unless credit explicitly allowed; taxes and fees are transfers to government; loan principal is not income or production.

**Inventory:** an item exists in exactly one inventory or custody location at a time; transfers decrease source and increase destination by the same amount; purchase requires seller ownership and stock; consumption removes exact quantity; spoilage is recorded; repair changes condition, never creates a second item; equipment assignment never duplicates a tool.

**Production:** recipes cannot run without required inputs, labour and operating conditions; outputs match recipe; by-products and waste recorded; a worker cannot use the same tool in two simultaneous jobs; a business cannot sell goods it does not own.

**Simulation:** daily food is not consumed twice; packed food is transferred from household stock before consumption; seasonal accounting does not repeat daily consumption; a person cannot work, sleep and travel simultaneously; an item cannot be equipped by multiple people; household satisfaction derives from actual conditions, not just cash.

**Persistence:** stable IDs, explicit timestamps, controlled RNG; save runtime state, not loaded script resources as save data.

## Activity and equipment enum values

Activities: `SLEEPING`, `WAKING`, `EATING`, `PREPARING_FOR_WORK`, `TRAVELLING`, `WORKING`, `RESTING`, `SOCIALIZING`, `HOUSEHOLD_TASK`, `SHOPPING`, `WORSHIP`, `SICK`, `UNEMPLOYED`, `IDLE`. Clothing slots: `BODY_CLOTHING`, `OUTER_CLOTHING`, `FOOTWEAR`, `HEADWEAR`, `GLOVES`, `ACCESSORY`.
