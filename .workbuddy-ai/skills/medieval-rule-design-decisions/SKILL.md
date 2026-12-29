---
name: medieval-rule-design-decisions
description: "Authoritative precedence and settled design decisions for Medieval Dominion. Load whenever a rule conflict appears between design documents, when working on time/season/accounting/attributes/renderer/Blender-Godot hand-off, or when checking asset budgets. This document wins where any other document disagrees."
agent_created: true
---

# Rule: Design Decisions (highest precedence)

**Source of truth:** `docs/rules/Medieval_Dominion_Design_Decisions.md`. Where any other document disagrees with it, **this one wins**. Read the full file before resolving a conflict; never edit `docs/` without asking the user explicitly.

## Settled rule conflicts

| Topic | Decision |
| --- | --- |
| Time | 1 season = 180 s at 1x = one visible representative day; people and animals age 1 year per season |
| Daily routine | Visual only: breakfast 20 s, travel and morning work 60 s, meal 20 s, work 40 s, home 20 s, sleep 20 s |
| Accounting | Food, fuel, wages, tax and needs settle once, at season end; packed food is a visual prop, not a second transaction |
| Attributes | Integers 0–100 everywhere |
| Born with | Strength, speed, technical, intellect, resilience (covers stamina, health, physical resilience); learning potential = intellect |
| Learned / cultural | Literacy, knowledge, job skills, religiousness; personality traits come after MVP |
| Genetic formula | Society System formula using both parents |
| Sex profiles | Mean offsets in a Resource: males +5 strength, females +5 religiousness, each applied once; no job, property or inheritance limits |
| Religiousness | 0.6 x same-sex parent + 0.4 x other parent, +/-10, plus sex offset |
| Partnering | Player proposes; refused only for close kin, age under 18, or religiousness gap over 70; gap over 50 costs satisfaction |
| Children | At most 6 births per couple; house capacity by level 5 / 6 / 8 residents |
| Child work | 0–13: no output (chores visual); 14–17: apprentice at 0.5 output |
| Inheritance | Surviving partner keeps home and money; after both die pay debts, equal shares to all children, no inherited debt beyond assets, leftover hundredths one each by PersonID; no heirs -> treasury |
| Orphans | Stay in family home with guardian (relative first, else government); shares held for support, treasury covers only shortfall |
| Money | Integers, hundredths of a coin; household owns it, family record holds no balance |
| Gold and wood | Coins are money; gold ore is a resource; in MVP wood is burned directly, separate firewood comes later |
| Renderer | GL Compatibility on GTX 950M-class hardware; no volumetric fog, use depth fog |

## Blender / Godot hand-off contract

Blender owns shapes, proportions, pivots, base colour/roughness/metallic (one value per material), `surface_bump` / `surface_scale` extras, skeletons and animation clips, damage/upgrade variants, preview-only terrain (`medieval_terrain.py`), and simplified meshes when automatic LOD fails. Godot owns everything else, including triplanar noise normal maps, runtime placement, MultiMesh, lights/weather/water/effects, LOD/culling/collision/navigation, and game rules/UI.

- Format GLB, 1 unit = 1 m, pivot on ground at plot centre, transforms applied.
- Names: `BLD_<Type>_L<level>`; farms add crop and stage.
- No ground plate, camera or light in an asset.
- Post-import script: `res://tools/medieval_post_import.gd`; shared materials go to `res://materials/`.
- Delete `res://materials/` and reimport after changing a material rule.

## Measured budgets and remaining work

Buildings L1: 14k–19k triangles, 16–22 materials; L2: 26k–31k, 34–39; L3: 44k–58k, 35–41; largest farm field about 146k triangles, about 10 materials. Each material is at least one draw call — merge near-identical colour shades (target 10 or fewer per building). Export single crop plants for MultiMesh instead of whole fields; farm field exports are for testing only, not final use.
