# icons/items

Full-colour 256×256 SVG icons (229 item files), catalogued in `../manifest.json`.

## Contents

- 229 `.svg` icons in 25 categories: Crop (17), Fruit (7), Fungi (4), Herb (4), Forest (7), Mineral (10), Animal product (9), Processed (25), Basic food (10), Meal (10), Animal feed (6), Work tool (20), Weapon (18), Ammunition (2), Shield (6), Body armour (10), Helmet (6), Riding (1), Clothing (16), Household (21), Money (1), Animal (7), Enemy (2), Course (7), Guard building (3).
- `backgrounds/` — 4 decorative rarity frames. See [backgrounds/README.md](backgrounds/README.md).

## Conventions

- `viewBox="0 0 256 256" width="256" height="256"`, layered gradients, no baked text.
- Filenames are `snake_case`; `manifest.json` ties each icon to an optional uppercase gameplay `id` and its `slug`.
- All currently implemented Godot items, goods, equipment, animals, enemies, courses and guard buildings have icons. UI chrome icons (`ui_*.svg`, category `UI`) are requested in `../WANTED.md`; any future request belongs there too.
