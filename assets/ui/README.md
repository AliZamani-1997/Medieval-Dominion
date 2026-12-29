# assets/ui

Interface assets for the M07 UI stage (menus, HUD, panels).

## Contents

- `icons/` — 58 hand-authored 64x64 SVG icons (white on transparent, tinted in code via `UiIcons` / `UiTheme`). See [icons/README.md](icons/README.md).

## Conventions

- Icons are vector SVGs in `res://assets/ui/icons/<name>.svg`; every file must be listed in `UiIcons.CATALOG` (checked by `tests/test_ui.gd`).
- Icons are monochrome white with transparency so the shared theme colors them per use (resource colors, readiness colors, season colors).
- No text glyphs inside icons: labels live next to icons, and every icon-only button carries a tooltip.
