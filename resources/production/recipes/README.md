# resources/production/recipes

One `WorkshopRecipe` per civilian production chain (Resource Economy §9, S8).

## Contents

- `recipe_planks.tres` — 2 wood -> 1 planks, sawmill, 20 s.
- `recipe_firewood.tres` — 1 wood -> 2 firewood, splitter, 10 s.
- `recipe_flour.tres` — 2 food -> 1 flour, mill, 20 s.
- `recipe_bread.tres` — 1 flour + 1 wood -> 2 bread, bakery, 25 s.
- `recipe_bricks.tres` — 2 clay + 1 wood -> 2 bricks, brickworks, 30 s.

## Conventions

- Inputs are consumed once when an order starts; outputs are created once when it completes.
- Market prices and yearly trader limits for clay and the processed goods live in `Market` (`scripts/economy/market.gd`).
