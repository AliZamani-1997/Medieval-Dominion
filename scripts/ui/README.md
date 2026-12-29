# scripts/ui

Runtime UI built in code with the shared theme and SVG icon family (M07).

## Contents

- `ui_theme.gd` — `UiTheme`: palette (parchment/dark wood/gold), code-built `Theme` with panel/button/label type variations, tooltip and progress styles, readiness/mood/season color helpers.
- `ui_icons.gd` — `UiIcons`: icon catalog and cached texture loader, icon/id maps (jobs, roles, seasons, readiness, activities, resources), `icon_rect`, `icon_button`, `small_icon_button`, `chip` helpers.
- `main_menu.gd` — `MainMenu`: title screen (crest, New Game, Continue, Settings, Quit); emits signals, sets `GameSession.load_on_start` for Continue and switches to `main.tscn`.
- `settings_panel.gd` — `SettingsPanel`: default speed, fullscreen and FPS counter selectors persisted through `GameSettings`.
- `pause_menu.gd` — `PauseMenu`: Esc overlay with Resume, Save Game, Load Game, Settings, Main Menu and Quit to Desktop; emits request signals handled by `main.gd`.
- `game_hud.gd` — `GameHud`: top bar (season icon, year, progress, coins/population/soldier chips, pause/speed/end-season icon buttons, optional FPS), side tabs for the panels and the bottom-centre toast.
- `society_panel.gd` — `SocietyPanel`: icon-driven household rows (coins, food, wood, stone, mood, living standard) and person rows (activity icon, job icon, job selector, fit stars); close button.
- `military_panel.gd` — `MilitaryPanel`: icon-driven soldier roster (role, readiness, morale, power, equipment, wage, Drill/Discharge buttons), citizen candidates (Recruit/Militia icon buttons), workshop recipe picker and produce/buy-material buttons, inline message.

## Conventions

- Panels and menus only submit validated manager commands (`PopulationManager`, `MilitaryManager`, `EquipmentManager`, `TimeController`, `SaveManager`); they never mutate simulation records.
- Every icon-only button carries a tooltip; every HUD value and panel row has an icon (checked by `tests/test_ui.gd`).
- Top-level controls under a `CanvasLayer` (HUD, pause menu) size themselves to the viewport explicitly and follow `size_changed`.
