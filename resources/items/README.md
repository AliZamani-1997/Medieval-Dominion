# resources/items

One `ItemDefinition` resource per durable item (Closed Living Economy §25 initial content set).

## Contents

- Clothing: `clothing_tunic.tres` (BODY_CLOTHING, 6 coins), `clothing_shoes.tres` (FOOTWEAR, 5), `clothing_cloak.tres` (OUTER_CLOTHING, 9), `clothing_cap.tres` (HEADWEAR, 3).
- Tools: `tool_axe.tres` (woodcutter, 7), `tool_pickaxe.tres` (quarryman, 7), `tool_hoe.tres` (farmer, 6), `tool_hammer.tres` (builder, 6.5).
- Furniture: `furniture_bed.tres` (12), `furniture_pot.tres` (4), `furniture_blanket.tres` (5), `furniture_chest.tres` (7).

## Conventions

- `base_price` is in hundredths of a coin; `wear_per_season` is condition lost while worn or used; `slot` is one of `BODY_CLOTHING`, `OUTER_CLOTHING`, `FOOTWEAR`, `HEADWEAR`, `GLOVES`, `ACCESSORY`.
- Prices are balance data and are tuned together with the job wages and market limits.
