# UI icons from `icons/` — single icon source and the pending UI icon list

**Date:** 2026-12-30
**Status:** Completed — every UI icon is mapped to `icons/items/<slug>.svg`; 27 UI names already use existing owner icons, 38 UI chrome icons requested in `icons/WANTED.md` and served by the monochrome placeholder until delivered

## Requested

"All game icons must be taken from the `icons/` folder, so if you need them in menus and anywhere else and if they are not in there, tell me to make them."

## Done

- **`UiIcons` reads the owner icon set** (`scripts/ui/ui_icons.gd`):
  - `OWNER_ICON_SLUGS` maps every UI icon name to its slug in `res://icons/items/`; `owner_path()`, `owner_slug()`, `uses_owner_icon()`, `pending_owner_icons()` expose the mapping.
  - `texture()` loads `icons/items/<slug>.svg` when the file exists (full colour) and otherwise falls back to the monochrome placeholder `assets/ui/icons/<name>.svg`; `tint_for()` returns white for owner icons (never tinted, as `icons/README.md` requires) and the UI colour for placeholders.
  - `icon_rect()`, `apply_color()` (runtime texture + tint updates), `set_button_icon()` (white icon states for full-colour icons, tinted states for placeholders), `icon_button()`, `small_icon_button()`, `chip()` and the new `chip_texture()` (chip around an explicit untinted owner texture) follow the same rule.
  - `copper` added to the resource icon map (`copper_ingot`).
- **Mapped to existing owner icons (no new art needed):**
  - goods: `coin`, `food`, `wood`, `stone`, `iron`, `leather`, `cloth`, `copper` → `coin`, `food`, `wood`, `stone`, `iron`, `leather`, `cloth`, `copper_ingot`
  - jobs: `job_farmer`, `job_woodcutter`, `job_quarryman`, `job_builder`, `job_guard` → `wheat`, `axe`, `pickaxe`, `hammer`, `spear`
  - soldiers, roles, gear: `soldier` → `bascinet`, `militia` → `club`, `role_infantry` → `sword`, `role_archer` → `bow`, `role_scout` → `dagger`, `role_quartermaster` → `ledger`, `role_leader` → `crown`, `sword` → `sword`, `shield` → `round_shield`, `armor` → `chainmail`, `bolt` → `arrows`
  - symbols: `flame` → `firewood`, `workshop` → `saw`, `pack` → `handcart`, `house` → `hearth`
- **38 UI chrome icons requested in `icons/WANTED.md`** (Persian, exact `ui_*` slugs, suggested art, where each is used): `ui_pause`, `ui_play`, `ui_speed`, `ui_clock`, `ui_new_game`, `ui_continue`, `ui_save`, `ui_load`, `ui_settings`, `ui_quit`, `ui_close`, `ui_info`, `ui_fullscreen`, `ui_gauge`, `ui_crest`, `ui_back` (optional), `ui_menu` (optional), `ui_check`, `ui_alert`, `ui_cross`, `ui_moon`, `ui_target`, `ui_star`, `ui_mood`, `ui_people`, `ui_person`, `ui_job_idle`, `ui_season_spring`, `ui_season_summer`, `ui_season_autumn`, `ui_season_winter`, `ui_weather_cloud`, `ui_weather_rain`, `ui_weather_fog`, `ui_weather_storm`, `ui_church`, `ui_school`, `ui_healer`. Each slug is already in `OWNER_ICON_SLUGS`; once the SVG is placed in `icons/items/` (and Godot re-imports) the UI uses it with no code change. `WANTED.md` also lists the existing-icon mapping and the updated rules.
- **Call sites updated** so full-colour icons are never tinted and icons that change at runtime keep the right colours: HUD (season, weather, toast, pause/play, tabs, speed), society panel (house icon, condition dot, activity/job icons, services), military panel (role, readiness, job, message, produce/buy buttons), main menu, pause menu, game-over panel.
- **House condition cue**: the society panel's household row now shows a small coloured dot (`ConditionDot`, green/yellow/red by condition, tooltip "House condition N%") next to the house icon instead of tinting the icon; the household tooltip with condition and housing score is unchanged.
- **Owner item icons used directly for lists and chips**:
  - `ProductionPanel`: 24 store chips use the full-colour item icon of each good (tools use their item icons) through `UiIcons.chip_texture`; recipe rows keep their full-colour output icons; the recipe line drops the workshop name (shown in tooltips) so inputs → outputs and duration fit without clipping.
  - `AnimalPanel`: species count chips and animal rows show the species icon (`animal_cow`, `animal_sheep`, `animal_chicken`, `animal_deer`, `animal_rabbit`, `animal_boar`, `animal_wolf`) instead of the generic category icon.
  - `MilitaryPanel`: store chips and buy buttons use the resource icons (wood, iron, copper, leather, cloth).
- **Docs**: `icons/WANTED.md` rewritten, `icons/README.md` and `icons/items/README.md` updated (single icon source, fallback rule), `scripts/ui/README.md` updated.
- **Tests**: `tests/test_ui.gd` (132 checks) checks the catalog (65 names, placeholder folder parity), that every catalog icon maps to a slug, that 28 owner names load from `icons/items/` (28 names incl. `copper`), that pending icons use the placeholder and are listed in `icons/WANTED.md`, untinted `icon_rect` for owner icons vs tinted placeholders, button icon colours (white for owner icons), `chip` and `chip_texture`.
- **Screenshots**: `screenshots/s10_industry.png` re-captured (store chips with item icons, copper Deliver button), `screenshots/s4_buyer_order.png` (society panel + HUD with owner icons for goods, jobs, gear, house/condition dot, and monochrome placeholders for the pending UI chrome).

## Verification

- All 21 suites pass (`tests/run_all.gd`): 3308 checks, 0 failures; main scene and main menu run headless without script errors.
- Screenshots captured with the real renderer and inspected (HUD, society panel, workshop panel, military panel, animal panel).

## Not verified

- The 38 `ui_*` icons are not delivered yet: until then those slots show the old monochrome placeholders (tinted), so the UI mixes full-colour item icons with monochrome chrome. No further code change is needed once the owner delivers them.
- No human playtest of icon readability at 16–22 px.

## Changed files

- Modified: `scripts/ui/ui_icons.gd`, `scripts/ui/game_hud.gd`, `scripts/ui/society_panel.gd`, `scripts/ui/military_panel.gd`, `scripts/ui/main_menu.gd`, `scripts/ui/pause_menu.gd`, `scripts/ui/game_over_panel.gd`, `scripts/ui/production_panel.gd`, `scripts/ui/animal_panel.gd`, `scripts/ui/item_icon_catalog.gd`, `tests/test_ui.gd`, `icons/WANTED.md`, `icons/README.md`, `icons/items/README.md`, `scripts/ui/README.md`, `tools/capture_screenshot.gd`, `docs/PROGRESS.md` (owner-approved progress file), project memory.
- New: `report/ui-icons-owner-set/README.md`, `screenshots/s4_buyer_order.png`.

## Decisions taken (recorded in docs/PROGRESS.md)

- `icons/` is the single icon source. UI icon names are mapped in `UiIcons.OWNER_ICON_SLUGS`; owner icons are full colour and never tinted, and the monochrome `assets/ui/icons/` set is only a temporary fallback for `ui_*` slugs that are not delivered yet.
- UI chrome icons live in `icons/items/` as `ui_<name>.svg` with manifest category `UI`; pending icons are listed in `icons/WANTED.md` (the test fails if a pending icon is missing from that list).
- House condition is shown with a coloured dot next to the house icon instead of tinting the icon.
