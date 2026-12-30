---
name: medieval-project-skills
description: "Mandatory entry skill for all work in the Medieval Dominion repository. Load this at the start of every task in this workspace, regardless of topic, to load and follow every project skill under .workbuddy-ai/skills/. Enforces the user's standing rule: always use the project's skills."
agent_created: true
---

# Medieval Dominion — Always Use Project Skills

## Standing rule

Always use the skills inside this project. At the start of every task in `H:/Game/Medieval-Dominion`, load and follow **all** project skills listed below. Do not skip them because a task looks small or unrelated; do not substitute ad-hoc conventions for the ones they define.

## Project skill index

| Skill | What it governs |
| --- | --- |
| `medieval-blender-assets` | All 3D items made in Blender; reuse `tools/blender/` first; category separation; `wanted/` request workflow; Blender vs Godot task split |
| `medieval-folder-readmes` | `README.md` summary in every project folder; update on every file/folder change |
| `medieval-naming-conventions` | Asset prefixes, GLB hand-off names, Godot identifiers, doc/tool/skill names, reference checks |
| `medieval-docs-and-reports` | `docs/` is read-only reference (ask explicitly before any change); task reports in `report/<task-name>/` |

### Rule skills (one per file in `docs/rules/`)

| Skill | Source rule document |
| --- | --- |
| `medieval-rule-design-decisions` | `Medieval_Dominion_Design_Decisions.md` — highest precedence, settled conflicts, hand-off contract |
| `medieval-rule-society-system` | `Medieval_Dominion_Society_System.md` |
| `medieval-rule-resource-economy` | `Medieval_Dominion_Resource_Economy.md` |
| `medieval-rule-closed-living-economy` | `Medieval_Dominion_Closed_Living_Economy.md` |
| `medieval-rule-family-generational-system` | `Medieval_Dominion_Family_and_Generational_System.md` |
| `medieval-rule-animal-system` | `Medieval_Dominion_Animal_System.md` |
| `medieval-rule-soldier-system` | `Medieval_Dominion_Soldier_System.md` |
| `medieval-rule-military-equipment-production` | `Medieval_Dominion_Military_Equipment_Production_System.md` |
| `medieval-rule-challenge-system` | `Medieval_Dominion_Challenge_System.md` |
| `medieval-rule-character-behavior-system` | `Medieval_Dominion_Character_Behaviour_System.md` — modes, priority loop, job chains, work share, call to arms/combat/training, age curve and growth, creative systems |

## Maintenance

- When a new project skill is created under `.workbuddy-ai/skills/`, add it to the index above in the same operation.
- When a project skill is renamed or removed, update this index in the same operation.
- Resolve conflicts between skills by the precedence rules in `docs/rules/Medieval_Dominion_Design_Decisions.md`; if still unclear, ask the user explicitly.
