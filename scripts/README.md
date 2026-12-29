# scripts

GDScript runtime code for the Godot 4 project.

## Contents

- `stage_builder.gd` — `StageBuilder`: shared low-contrast daylight setup (sky, AgX tonemap, depth fog, sun), ground plane, GLB spawning and mesh extraction helpers.
- `main.gd` — main scene: village from imported GLBs, MultiMesh crop plots, society wiring (season settlement on season change, N = end season, daily activity from the clock), military wiring (M04: `MilitaryManager` node, simulation-time advance respecting pause/time scale, save/load, M = military panel), HUD and hotkeys.
- `test_stage.gd` — visual QA gallery: lays out all 9 building levels and 7x5 crop plants; Home resets the overview camera.
- `isometric_camera.gd` — fixed-angle orthographic isometric camera with ground-plane pan, stepped zoom and bounds clamping.
- `time_controller.gd` — simulation clock: 180 s seasons at 1x, pause, 1x/2x/4x speed, `skip_season()`, season/year signals.
- `save_manager.gd` — save/load skeleton with schema version (`user://saves/savegame.json`).
- `society/` — people, households, jobs, society rules, season settlement, items/purchases, living standards. See [society/README.md](society/README.md).
- `economy/` — treasury ledger and fixed-price market. See [economy/README.md](economy/README.md).
- `items/` — durable item definitions and instances. See [items/README.md](items/README.md).
- `simulation/` — visual daily schedule. See [simulation/README.md](simulation/README.md).
- `military/` — M04 Soldier System and Military Equipment System (profiles, recruitment, militia, roles, training, wages, equipment, production, repair, recovery, salvage). See [military/README.md](military/README.md).
- `ui/` — runtime UI panels. See [ui/README.md](ui/README.md).

## Conventions

- Class names PascalCase, functions/variables snake_case, constants UPPER_SNAKE_CASE (see `medieval-naming-conventions` skill).
- Simulation systems follow the rule skills `medieval-rule-*`; runtime state is `RefCounted` data, nodes are bodies only.
