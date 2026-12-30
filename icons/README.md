# icons

Owner-authored full-colour 256×256 item icon set for Medieval Dominion (inventory / item / resource art).

## Contents

- `manifest.json` — catalog of 198 item icons (`name`, `category`, `id`, `slug`, `file`).
- `WANTED.md` — requested icons still missing for live Godot items, animals, courses and encounter UI; includes the decorative rarity-background guide.
- `items/` — 198 SVG item icons across 21 categories. See [items/README.md](items/README.md).

## Conventions

- These are **full-colour inventory icons**; never modulate/tint them (gradients carry the art). Monochrome 64×64 UI chrome remains in `assets/ui/icons/` and `UiIcons`.
- `scripts/ui/item_icon_catalog.gd` maps live Godot IDs to `icons/items/<slug>.svg` and to the decorative rarity backgrounds.
- Backgrounds indicate rarity/value visually only and have **no gameplay effect**.
- Add new icons inside `items/` and register them in `manifest.json` using `snake_case` slugs (see `WANTED.md`).
