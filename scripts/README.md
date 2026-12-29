# scripts

GDScript runtime code for the Godot 4 project.

## Contents

- `stage_builder.gd` — `StageBuilder`: shared low-contrast daylight setup (sky, AgX tonemap, depth fog, sun), ground plane, GLB spawning and mesh extraction helpers.
- `main.gd` — M00 foundation scene: sample village from imported GLBs, crop plots placed with `MultiMeshInstance3D` from single-plant GLBs, HUD and hotkeys.
- `test_stage.gd` — visual QA gallery: lays out all 9 building levels and 7x5 crop plants; Home resets the overview camera.
- `isometric_camera.gd` — fixed-angle orthographic isometric camera with ground-plane pan, stepped zoom and bounds clamping.
- `time_controller.gd` — simulation clock: 180 s seasons at 1x, pause, 1x/2x/4x speed, season/year signals.
- `save_manager.gd` — save/load skeleton with schema version (`user://saves/savegame.json`).

## Conventions

- Class names PascalCase, functions/variables snake_case, constants UPPER_SNAKE_CASE (see `medieval-naming-conventions` skill).
- Simulation systems follow the rule skills `medieval-rule-*`; runtime state is `RefCounted` data, nodes are bodies only.
