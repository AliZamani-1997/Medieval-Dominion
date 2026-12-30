# scripts

GDScript runtime code for the Godot 4 project.

## Contents

- `stage_builder.gd` — `StageBuilder`: shared low-contrast daylight setup (sky, AgX tonemap, depth fog, sun), ground plane, GLB spawning and mesh extraction helpers.
- `main.gd` — game scene: village from imported GLBs on the S13 procedural terrain region, MultiMesh crop plots, society + military + animals + weather + challenges wiring (season settlement, simulation-time advance respecting pause/time scale), living village visuals, environment decor, visual day cycle, icon HUD, panels, pause menu, game-over overlay, S14 tutorial card (`TutorialOverlay` fed by `TutorialManager`), save/load and hotkeys (`Esc` pause menu, `Space` pause, `T` speed, `N` end season, `C` society panel, `M` military panel, `K` challenges panel, `P` workshop panel, `A` animal panel, `F5` save, `F9` load).
- `game_session.gd` — `GameSession`: cross-scene flag telling the game scene to load the save (set by the main menu's Continue button).
- `game_settings.gd` — `GameSettings`: persisted UI settings (default speed, fullscreen, FPS counter, graphics quality Low/Medium/High/Ultra) in `user://settings.cfg`.
- `test_stage.gd` — visual QA gallery: lays out all 9 building levels and 7x5 crop plants; Home resets the overview camera.
- `isometric_camera.gd` — fixed-angle orthographic isometric camera with ground-plane pan, stepped zoom and bounds clamping.
- `time_controller.gd` — simulation clock: 180 s seasons at 1x, pause, 1x/2x/4x speed, `set_speed_index()`, `skip_season()`, season/year signals.
- `save_manager.gd` — save/load with schema version (`user://saves/savegame.json`), `has_save()`, `migrate()` with `MIGRATIONS = {1: "v1_to_v2"}` (S14 schema v2 adds the `"tutorial"` section; v1 saves load with the tutorial finished and skipped).
- `core/` — cross-system infrastructure: the central `EventBus` (S2). See [core/README.md](core/README.md).
- `production/` — S8/S10 civilian workshops: `WorkshopRecipe` and `ProductionManager` (buy raw inputs, run recipes over simulation time, sell outputs within trader limits, forged tools restocking the market shelf, armoury material delivery). See [production/README.md](production/README.md).
- `behaviour/` — Character Behaviour System core: `Activity`, `JobStep`, `JobChain`, `BehaviourRules`, `BehaviourManager` (control modes, priority decision loop, job chains, work share, energy/spirit, free time, bell, ambitions, earned names). See [behaviour/README.md](behaviour/README.md).
- `society/` — people, households, jobs, society rules, season settlement, items/purchases, living standards. See [society/README.md](society/README.md).
- `economy/` — treasury ledger and fixed-price market. See [economy/README.md](economy/README.md).
- `items/` — durable item definitions and instances. See [items/README.md](items/README.md).
- `simulation/` — visual daily schedule, weather controller and the M08 villager/soldier body layer. See [simulation/README.md](simulation/README.md).
- `military/` — M04 Soldier System and Military Equipment System (profiles, recruitment, militia, roles, training, wages, equipment, production, repair, recovery, salvage) plus `combat/` (S11 call to arms, combat encounters, squads, orders/stances/formations and guard-building training). See [military/README.md](military/README.md).
- `animals/` — M05 Animal System: species, individuals, hunting, background populations, domestication, products, visuals. See [animals/README.md](animals/README.md).
- `challenges/` — M05 Challenge System: definitions, instances, detection, random events, chains, responses, failure configuration, difficulty. See [challenges/README.md](challenges/README.md).
- `tutorial/` — S14 guided tutorial: `TutorialManager` first-steps checklist (jobs, first season, workshop order, challenges panel) with save/load. See [tutorial/README.md](tutorial/README.md).
- `world/` — environment layer: S13 procedural terrain region, day cycle, water material and the M06 decor (town buildings, forest, grass, rocks, pond, roads, weather effects, quality presets). See [world/README.md](world/README.md).
- `ui/` — M07 interface: theme, icon catalog, main menu, settings, HUD, pause menu, challenge panel, game-over overlay and icon-driven panels. See [ui/README.md](ui/README.md).

## Conventions

- Class names PascalCase, functions/variables snake_case, constants UPPER_SNAKE_CASE (see `medieval-naming-conventions` skill).
- Simulation systems follow the rule skills `medieval-rule-*`; runtime state is `RefCounted` data, nodes are bodies only.
- UI code only displays authoritative data and submits validated manager commands; it never edits simulation records directly.
