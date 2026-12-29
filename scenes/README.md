# scenes

Godot scene files (`.tscn`).

## Contents

- `main.tscn` — main scene: `Main` root (`main.gd`) with `TimeController`, `Society` (`PopulationManager`) and `IsometricCamera` (current camera). Environment, sun, ground, village, crop plots and the society panel are created in code.
- `test_stage.tscn` — visual QA gallery scene: every exported building level and every crop growth stage laid out for inspection; wide isometric camera (`view_size` 84, target (0, 0, 6)).

## Conventions

- `main.tscn` is the project main scene configured in `project.godot`.
