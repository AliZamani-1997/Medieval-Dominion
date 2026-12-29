# scenes

Godot scene files (`.tscn`).

## Contents

- `main_menu.tscn` — title screen (M07): `MainMenu` root (`scripts/ui/main_menu.gd`) with crest, New Game, Continue, Settings and Quit; all layout is built in code with the shared `UiTheme`.
- `main.tscn` — game scene: `Main` root (`main.gd`) with `TimeController`, `Society` (`PopulationManager`) and `IsometricCamera` (current camera). Environment, sun, ground, village, crop plots, `MilitaryManager`, icon HUD, society/military panels and the pause menu are created in code.
- `test_stage.tscn` — visual QA gallery scene: every exported building level and every crop growth stage laid out for inspection; wide isometric camera (`view_size` 84, target (0, 0, 6)).

## Conventions

- `main_menu.tscn` is the project main scene configured in `project.godot`; New Game and Continue switch to `main.tscn` (`GameSession.load_on_start` tells the game scene to load the save).
- `main.tscn` remains directly runnable for tests and screenshots.
