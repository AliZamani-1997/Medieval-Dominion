# icons/items/backgrounds

Four decorative 256×256 SVG frames encoding an item's rarity/value.

## Contents

- `level_1_green.svg` — Common (raw materials, basic food, basic tools/clothing).
- `level_2_blue.svg` — Uncommon (processed goods, standard militia gear).
- `level_3_purple.svg` — Rare (fine weapons/armour, uncommon ores).
- `level_4_red.svg` — Epic / high value (gold ore, full plate, heirlooms).

## Conventions

- **Visual only:** these frames have no effect on gameplay, economy, stats, drop chances or production. `ItemIconCatalog.background_for()` is a UI helper only.
- Combine a frame behind an `icons/items/<slug>.svg` icon; do not embed the frame inside the item SVG.
