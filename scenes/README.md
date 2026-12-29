# scenes

Godot scene files (`.tscn`).

## Contents

- `main.tscn` — main scene (M00): `Main` root with `main.gd`, `TimeController` node and `IsometricCamera` (current camera). Environment, sun, ground, village and crop plots are created by `scripts/main.gd`.
- `test_stage.tscn` — visual QA gallery scene: every exported building level and every crop growth stage laid out for inspection; wide isometric camera (`view_size` 84, target (0, 0, 6)).

## Conventions

- `main.tscn` is the project main scene configured in `project.godot`.
