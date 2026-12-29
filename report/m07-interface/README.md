# M07 — Game interface: menus, HUD and icons

**Date:** 2026-12-29
**Status:** Completed

## Requested

Add a roadmap stage for the game menu and menu items/icons and implement it fully, because text-only UI everywhere is not appealing. The user chose (explicitly, via question) to record the new stage as **M07** at the end of the roadmap without renumbering existing milestones, and to implement the full scope.

## Done

- **Roadmap (approved docs change):** `docs/roadmap/Roadmap.md` — added `### M07 — Game interface: menus, HUD and icons` (Build + Exit) and the matching row in the milestone summary table. Existing milestones M00–M06 are unchanged.
- **Icon family:** 58 hand-authored 64x64 white SVG icons in `assets/ui/icons/` (resources, jobs, seasons, time controls, soldier roles/readiness, equipment, menu actions) with per-folder README and `UiIcons.CATALOG` + id maps.
- **Theme and helpers:** `scripts/ui/ui_theme.gd` (`UiTheme`: palette, code-built `Theme` with panel/button/label type variations, tooltip/progress styles, readiness/mood/season colors) and `scripts/ui/ui_icons.gd` (`UiIcons`: cached textures, `icon_rect`, `icon_button`, `small_icon_button`, `chip`, id→icon maps).
- **Main menu:** `scenes/main_menu.tscn` + `scripts/ui/main_menu.gd` (`MainMenu`: crest, title, subtitle, New Game, Continue (enabled only with a save), Settings, Quit; radial glow backdrop; footer version). `project.godot` main scene switched to `scenes/main_menu.tscn`; `scripts/game_session.gd` (`GameSession.load_on_start`) carries the Continue choice into the game scene.
- **Settings:** `scripts/ui/settings_panel.gd` (`SettingsPanel`: default game speed, fullscreen, FPS counter) persisted by `scripts/game_settings.gd` (`GameSettings`, `ConfigFile` at `user://settings.cfg`); `TimeController.set_speed_index()` and `SaveManager.has_save()` added.
- **Pause menu:** `scripts/ui/pause_menu.gd` (`PauseMenu`: Esc overlay with Resume, Save Game, Load Game, Settings, Main Menu, Quit to Desktop; settings card nested; `handle_back()` for Esc layering).
- **HUD:** `scripts/ui/game_hud.gd` (`GameHud`: full-width top bar with season icon/name, year, season progress, coin/population/soldier chips, pause/speed/end-season icon buttons, optional FPS; side tabs for the panels; bottom-centre toast). Replaces the old multi-line text HUD label.
- **Icon-driven panels:** rewrote `scripts/ui/society_panel.gd` (household rows with coin/food/wood/stone/mood/star icons; person rows with activity icon, job icon, job selector and fit stars; close button) and `scripts/ui/military_panel.gd` (soldier rows with type/role/readiness icons, morale/power/equipment/wage chips, Drill/Discharge icon buttons; citizen rows with Recruit/Militia icon buttons; workshop recipe picker, Produce and buy-material buttons; inline message). Both emit `close_requested` and rebuild rows on signature change.
- **Main scene wiring:** `scripts/main.gd` — creates `GameHud`, both panels (closed by default), `PauseMenu`; HUD tabs and hotkeys (`C`, `M`) toggle panels; `Esc` opens/closes the pause menu and pauses the clock (restoring the previous state); pause menu Save/Load reuse `_save()`/`_load()`; toasts report season settlements and save/load results; `GameSession.load_on_start` resumes a save; `GameSettings` default speed is applied.
- **Tests:** `tests/test_ui.gd` (5 groups, 113 checks): icon catalog/folder parity and maps, theme variations and colors, settings round trip, speed index, main menu buttons/signals/settings/Continue state, HUD controls/chips/toast, society and military panel rows/commands/tooltips, pause menu signals/settings/Esc layering, icon-only button tooltips, and full main-scene flow (tabs, Esc pause, save → recruit → load, continue via `GameSession`).
- **Tooling and screenshots:** `tools/capture_screenshot.gd` gained `pause`/`settings` flags and opens both panels for `military`; captured `screenshots/main_m07_menu.png`, `main_m07_hud.png`, `main_m07_pause.png`.

## Verification

- `test_society.gd`: `RESULT checks=315 failures=0`
- `test_family.gd`: `RESULT checks=100 failures=0`
- `test_economy.gd`: `RESULT checks=90 failures=0`
- `test_military.gd`: `RESULT checks=421 failures=0`
- `test_ui.gd`: `RESULT checks=113 failures=0`
- `godot --headless --path . --quit-after 5` runs the main menu cleanly; `res://scenes/main.tscn` runs headless cleanly.
- Real-renderer captures (`opengl3`, 1600x900) inspected: menu, HUD with both panels + toast, and pause menu render without clipping or oversized icons.

## Docs touched

- `docs/roadmap/Roadmap.md` — added M07 section and summary row. Explicit user approval was given in this session (question: how to record the new stage; user selected "افزودن به‌عنوان M07").

## Open items / Next steps

- No new 3D assets were needed; the UI is 2D vector icons only. Soldier/equipment world models remain M06 graphics work.
- Settings currently cover default speed, fullscreen and FPS counter; audio/volume will follow when sound exists.
- Next roadmap milestones: M05 world simulation (animals, weather, challenges), M06 graphics/performance.
