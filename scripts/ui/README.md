# scripts/ui

Runtime UI built in code with the shared theme and SVG icon family (M07, extended in M05).

## Contents

- `ui_theme.gd` — `UiTheme`: palette (parchment/dark wood/gold), code-built `Theme` with panel/button/label type variations, tooltip and progress styles, readiness/mood/season color helpers.
- `ui_icons.gd` — `UiIcons`: icon catalog (65 monochrome 64×64 icons) and cached texture loader, icon/id maps (jobs, roles, seasons, weather, services, readiness, activities, resources), `icon_rect`, `icon_button`, `small_icon_button`, `chip` helpers.
- `item_icon_catalog.gd` — `ItemIconCatalog`: maps live Godot good/item/equipment/combat/crop IDs to the owner-authored full-colour 256×256 item icons in `res://icons/items/` (`manifest.json`); untinted `item_rect()` and decorative rarity background lookup (visual only, no gameplay effect). Covers the S8 and S10 goods (ores, coal, raw hide, raw wool, flax, iron, copper, leather, cloth, linen) and the four tool items. Used by `ProductionPanel` recipe rows. Missing icons requested in `icons/WANTED.md`.
- `main_menu.gd` — `MainMenu`: title screen (crest, New Game, Continue, Settings, Quit); emits signals, sets `GameSession.load_on_start` for Continue and switches to `main.tscn`.
- `settings_panel.gd` — `SettingsPanel`: default speed, fullscreen, FPS counter and graphics quality (Low/Medium/High/Ultra) selectors persisted through `GameSettings`.
- `pause_menu.gd` — `PauseMenu`: Esc overlay with Resume, Save Game, Load Game, Settings, Main Menu and Quit to Desktop; emits request signals handled by `main.gd`.
- `game_hud.gd` — `GameHud`: top bar (season icon, year, progress, weather chip, coins/population/soldier chips, pause/speed/end-season icon buttons, optional FPS), side tabs (society, military, challenges, workshops, animals `Tab_pack`) and the bottom-centre toast.
- `animal_panel.gd` — `AnimalPanel` (S9): species count chips (active + distant), one row per living active animal with health, condition, hunger, behavior state, wild/domestic status, taming progress, group, owner, work and caretaker, plus Hunt / Tame / Domesticate / Work / Caretaker icon buttons and an inline message.
- `production_panel.gd` — `ProductionPanel` (S8/S10): 24 workshop store chips (raw inputs, processed goods, tools), a scrollable recipe list (`RecipeScroll`) with one row per recipe (full-colour output icon, inputs -> outputs, duration, workshop, status idle / % for the running recipe / busy for the other recipe of the same workshop, Buy raw inputs / Start / Sell buttons, plus Deliver on iron, leather and cloth rows to hand the stored units to the military armoury store); tooltips and disabled states on every button.
- `society_panel.gd` — `SocietyPanel`: icon-driven household rows (coins, food, wood, stone, mood, living standard; house icon tinted and tooltipped by house condition, name tooltip with condition and housing score) and person rows (activity icon, job icon, job selector, fit stars, personal satisfaction mood stat; name tooltip lists hunger/fatigue/warmth/health/social need); S6 services row (school, church, healer buttons showing cost or "Open", disabled when unaffordable or already open); population chip shows the current goal (20, then 50); close button.
- `military_panel.gd` — `MilitaryPanel`: icon-driven soldier roster (role, readiness, morale, power, equipment, wage, Drill/Discharge buttons), citizen candidates (Recruit/Militia icon buttons), workshop recipe picker and produce/buy-material buttons, inline message.
- `challenge_panel.gd` — `ChallengePanel`: active challenges sorted by severity with description, duration, severity label and the response buttons of each definition; inline message.
- `game_over_panel.gd` — `GameOverPanel`: failure overlay with the reason, Load Last Save and Main Menu buttons.

## Conventions

- Panels and menus only submit validated manager commands (`PopulationManager`, `MilitaryManager`, `EquipmentManager`, `ChallengeManager`, `TimeController`, `SaveManager`); they never mutate simulation records.
- Every icon-only button carries a tooltip; every HUD value and panel row has an icon (checked by `tests/test_ui.gd`).
- Top-level controls under a `CanvasLayer` (HUD, pause menu, game-over overlay) size themselves to the viewport explicitly and follow `size_changed`.
