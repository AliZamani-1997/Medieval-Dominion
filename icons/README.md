# icons

Owner-authored full-colour 256×256 item icon set for Medieval Dominion (inventory / item / resource art).

## Contents

- `manifest.json` — catalog of 229 item icons (`name`, `category`, `id`, `slug`, `file`).
- `WANTED.md` — single place for future icon requests (currently none pending) and the decorative rarity-background guide.
- `items/` — 229 SVG item icons across 25 categories. See [items/README.md](items/README.md).

## Conventions

- These are **full-colour inventory icons**; never modulate/tint them (gradients carry the art). Monochrome 64×64 UI chrome remains in `assets/ui/icons/` and `UiIcons`.
- `scripts/ui/item_icon_catalog.gd` maps live Godot IDs to `icons/items/<slug>.svg` and to the decorative rarity backgrounds.
- Backgrounds indicate rarity/value visually only and have **no gameplay effect**.
- Add new icons directly inside `items/` and register them in `manifest.json` using `snake_case` slugs; list any missing icon in `WANTED.md` (no separate `wanted/` folder).
