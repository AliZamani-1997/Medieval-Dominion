# icons

Owner-authored full-colour 256×256 icon set for Medieval Dominion — the single icon source of the game (items, goods, animals, UI).

## Contents

- `manifest.json` — catalog of 229 item icons (`name`, `category`, `id`, `slug`, `file`).
- `WANTED.md` — single place for icon requests: 38 UI chrome icons (`ui_*`) still pending, the mapping of UI names to existing icons, and the decorative rarity-background guide.
- `items/` — 229 SVG item icons across 25 categories. See [items/README.md](items/README.md).

## Conventions

- These are **full-colour icons**; never modulate/tint them (gradients carry the art).
- `scripts/ui/ui_icons.gd` (`UiIcons`) maps every UI icon name to `icons/items/<slug>.svg` through `OWNER_ICON_SLUGS`; `scripts/ui/item_icon_catalog.gd` maps live Godot good/item/equipment/animal IDs to the same folder.
- Icons whose `ui_*` slug is not delivered yet fall back to the monochrome 64×64 placeholders in `assets/ui/icons/` (tinted); once the SVG is added to `icons/items/` (and Godot re-imports it) the UI picks it up with no code change.
- Backgrounds indicate rarity/value visually only and have **no gameplay effect**.
- Add new icons directly inside `items/` and register them in `manifest.json` using `snake_case` slugs; list any missing icon in `WANTED.md` (no separate `wanted/` folder).
