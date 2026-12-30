# Medieval Dominion — Project Memory

## Standing rules
- At the start of every task load `medieval-project-skills` and follow all project skills under `.workbuddy-ai/skills/` (folder READMEs, naming, Blender assets, docs read-only, ten `medieval-rule-*` rule skills).
- `docs/` is read-only unless the owner approves a specific change. Work reports go to `report/<task-name>/README.md`. Every folder keeps an English `README.md` updated with the change.
- Live status, open problems and decisions: `docs/PROGRESS.md` (keep current). Detailed history: `.workbuddy-ai/memory/<date>.md`.

## Toolchain
Godot 4.8 (`C:\Godot_v4.8`), Blender 5.3 (`C:\Program Files\Blender Foundation\Blender 5.3`), GL Compatibility, project root = repo root. After a fresh checkout run `godot --headless --path . --import`. Tests: `godot --headless --path . --script res://tests/run_all.gd`.

## Current state (branch `roadmap/initial`)
- M00–M08 of old roadmap done. Work follows `docs/roadmap/New_Roadmap.md` (S0–S14).
- Done: S0 audit, S1 asset pipeline (LOD1, ≤10 materials), S2 foundations (EventBus shared instance, SaveManager.migrate), S3 founders/jobs gate, S6 services/learning/goals, S7 household depth (ration, meals, spoilage), S8 production + living standards (recipes/ProductionManager, house condition, needs, routines), S9 animals (herds, threats, feeding, work), Character Behaviour System core (commit 693a217): `scripts/behaviour/` Activity/JobStep/JobChain/BehaviourRules/BehaviourManager, chains in `resources/behaviour/chains/`, modes ASSIGNED/FREE/COMMAND, priority loop, work_share, bell, chronicle, ambitions, save/load.
- S11 done (behaviour rule §5–§6): `scripts/military/combat/` CombatRules/CombatManager/TrainingManager + `resources/military/combat/` (policy, weapons, shields, armour, courses, guard buildings); call to arms/militia, items→role, encounters, morale/wounds, squads/orders/stances/formations, guard training (caps, instructor, decay, drill day); `PersonData` combat fields; `main.gd`/`MilitaryPanel` wiring; screenshot `screenshots/s11_to_arms.png`.
- S10 done (industry chains): 9 new `WorkshopRecipe` .tres (smelter iron/copper, tannery leather, weaver cloth/linen, blacksmith axe/pickaxe/hoe/hammer); `Market` new goods/prices/limits (iron/leather/cloth equal armoury material prices, `trader_bought` derived from `TRADER_LIMITS`); `ProductionManager` 9 workshops, workshop-order `recipe_ids()`, `raw_input_cost`/`needs_raw_inputs`, `is_tool_good` + tool sale restocking `market.item_stock`, `supply_military()` to the armoury store; `ProductionPanel` 24 chips + `RecipeScroll` + Deliver + idle/%/busy status; `ItemIconCatalog` new good slugs; `production.equipment = military.equipment`; `tests/test_s10_industry.gd` (277), `test_production.gd` 128; screenshot `screenshots/s10_industry.png`; report `report/s10-industry/README.md`.
- Tests: 20 suites, 3203 checks, all green (`tests/run_all.gd`).
- Not built: behaviour rule §11 age curve + §12 growth (owner decision), character card/armoury UI, friendships/heirlooms/festivals, attachable gear visuals; S4 buyer order; S5 200-season gate (runs 110); S10 leftovers (copper consumer recipe, glass/lime/sand chains, workshop buildings); S12 checklist; S13 terrain/benchmarks; S14 tutorial/export.
- Open: owner decisions listed in `docs/PROGRESS.md` (adopt §11/§12 now or later; next stage; copper use).
