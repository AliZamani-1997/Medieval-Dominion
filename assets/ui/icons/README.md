# assets/ui/icons

65 white-on-transparent 64x64 SVG icons for the M07 interface (extended by M05 weather and S6 services). Loaded and cached by `UiIcons` (`scripts/ui/ui_icons.gd`).

## Contents

- Resources and status: `coin`, `food`, `wood`, `stone`, `iron`, `leather`, `cloth`, `mood`, `house`, `star`, `people`, `person`.
- Jobs and activities: `job_farmer`, `job_woodcutter`, `job_quarryman`, `job_builder`, `job_guard`, `job_idle`.
- Seasons and time: `season_spring`, `season_summer`, `season_autumn`, `season_winter`, `pause`, `play`, `speed`, `clock`.
- Weather (M05): `weather_cloud`, `weather_rain`, `weather_fog`, `weather_storm`.
- Public services (S6): `school`, `church`, `healer`.
- Military and equipment: `soldier`, `militia`, `role_infantry`, `role_archer`, `role_scout`, `role_quartermaster`, `role_leader`, `check`, `alert`, `moon`, `target`, `cross`, `workshop`, `sword`, `shield`, `armor`, `pack`, `flame`, `bolt`.
- Menu and actions: `new_game`, `continue`, `save`, `load`, `settings`, `quit`, `back`, `close`, `menu`, `info`, `crest`, `fullscreen`, `gauge`.

## Conventions

- 64x64 `viewBox`, `stroke="#ffffff"` / `fill="#ffffff"`; no baked colors, no text glyphs.
- Godot imports each SVG as a texture (`.svg.import` files are committed); add new icons to `UiIcons.CATALOG` and the folder README in the same change.
