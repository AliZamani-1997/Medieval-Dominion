# Medieval Dominion — Progress

Live status for `docs/roadmap/New_Roadmap.md` (S0–S14). Read this at the start of every session and keep it current: stage, finished tasks, open problems, decisions taken. Full evidence lives in `report/<task-name>/`.

## Current stage

**S6 — Satisfaction, services and first events: tasks done, waiting for the owner's 30-minute first-playable playtest (gate).**
S0, S1 and S2 are done; S3, S4, S5, S9, S11, S12 already existed from M01–M05.

## Finished stages and tasks

- **S0 — Audit and baseline (done, owner-approved 2026-12-29)** — report `report/s0-audit/README.md`.
  - Inventory, toolchain, headless runner `tests/run_all.gd`, baseline main scene 18.34–18.79 ms (53–54.5 FPS), 1351–1354 draw calls, ~678.8k primitives, 92.4 MB static memory on GTX 950M; S1–S14 comparison with conflicts.
- **S1 — Asset pipeline slice (done, owner approved by moving on 2026-12-29)** — report `report/s1-asset-pipeline/README.md`.
  - Materials collapsed to 10 per building (was 10–24), `_LOD1.glb` proxies (25% triangles, 4 materials), 18 curated buildings replaced, 186 shared materials rebuilt.
  - `StageBuilder.spawn_model` adds static collision box, `NavigationObstacle3D` and 80 m LOD1 switching to buildings.
  - 30-building profile: draw calls 1391 → 658 (view 75), 914 → 436 (view 34); frame time flat; static memory +14.5 MB. `tests/test_assets.gd` (254 checks).
- **S2 — Foundations gate confirmed (2026-12-29)** — report `report/s2-foundations/README.md`.
  - Central `EventBus` (`scripts/core/event_bus.gd`, shared instance, no autoload) wired to treasury, society and challenge events.
  - `SaveManager.migrate()` migration hook (schema stays version 1; rejects newer/0/missing versions).
  - `tests/test_foundations.gd` (47 checks): clock, IDs, seeded RNG, ledger conservation across 8 seasons, no negative village account, EventBus events, save → load → save identical (second cycle byte-identical).
- **S6 — services, learning, goals (tasks done 2026-12-29, gate pending owner playtest)** — report `report/s6-services/README.md`.
  - Public services school (150.00), church (120.00), healer (100.00): one-time treasury → trader payment through `open_service()`; satisfaction and death effects already wired.
  - Learning: school literacy `5 + Intellect/20` and knowledge `+3` (ages 6–17, not apprenticed), home literacy `+2` with a literate adult, work knowledge `+1`, apprentice double job-skill gain, church religiousness drift `+1` from age 6.
  - Goals 20 then 50 (`population_goal()`), HUD and society panel show the current goal; society panel services row with three new icons (65 total).
  - `tests/test_services.gd` (44 checks); screenshot `screenshots/s6_services.png`.

## Earlier milestones (own roadmap M00–M08, complete)

M00 foundation, M01 society, M02 family/inheritance/loans/save-load, M03 living economy, M04 military, M07 interface, M08 living village, M05 world simulation, M06 graphics — commits `b4abd49` … `4fbaa5a`; reports `report/m04-military/` … `report/m08-living-village/`. These map onto New_Roadmap stages S0–S14 as listed in `report/s0-audit/README.md`.

## Open problems

- **S4:** Society §6 buyer order (other families, then government, then trader) is not implemented; households sell and buy only through the trader.
- **S5:** gate test runs 110 seasons, roadmap asks 200.
- **S6:** first-playable owner playtest not done; service costs and learning rates are untested by a human.
- **S7/S8:** personal inventory, representative-day ration, personal needs, production recipes (planks, firewood, flour, bread, bricks) and near/distant people simulation are missing; `packed_food` and `house_condition` are stored fields only.
- **S10:** no iron/copper smelting, leather or textile chains (equipment recipes consume bought materials directly).
- **S13:** no terrain mesh, procedural regional maps, day cycle, water animation or attachable equipment; the seven Graphics §17 benchmark scenes are not built; navigation region bake still to come when pathfinding is designed.
- **S14:** no tutorial, balance passes, save migration entries (hook exists), or export builds.
- Save fidelity detail: free-form history records (`military` history payloads, `animals.season_products`, `challenges.event_history`) return ints as floats and `StringName` ids as strings after the first JSON load; values compare equal and the second save/load cycle is byte-identical.
- Docs drift (owner approval needed to edit `docs/`): Design Decisions §3 material table (16–22 / 34–39 / 35–41) is stale against measured 10 / 10 / 10; old `Roadmap.md` M03/M06 status lines are out of date.

## Decisions taken

- 2026-12-29 — S6 service costs: school 150.00, church 120.00, healer 100.00 (starting values, treasury → trader).
- 2026-12-29 — S6 learning: school literacy `5 + Intellect/20`, knowledge `+3`; home `+2`; work knowledge `+1`; apprentice skill ×2; church drift `+1` from age 6 (integer attributes, rounded per season).
- 2026-12-29 — S2: `EventBus` is a shared-instance `RefCounted` (no autoload); save schema stays at version 1 with a migration hook.
- 2026-12-29 — S1: material budget 10 per building, LOD1 at 4 materials, 80 m switch distance.
- 2026-12-29 — S0 gate approved; `docs/PROGRESS.md` created by owner approval (New_Roadmap §0.7).
- Earlier: `docs/` is read-only unless the owner explicitly approves a specific change; work reports live in `report/<task-name>/`.

## Decisions needed from the owner

- S6 gate: play the first playable (30 minutes) and report blockers; are the service costs and learning rates acceptable?
- Whether to cast free-form history payloads so the first save/load cycle is byte-identical too.
- After S6: S7/S8 (personal inventory, representative-day ration, production recipes, workshops) or S5 200-season evidence first.
