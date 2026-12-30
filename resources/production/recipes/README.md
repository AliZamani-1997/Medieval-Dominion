# resources/production/recipes

One `WorkshopRecipe` per civilian production chain (Resource Economy §9, S8 and S10).

## Contents

S8 chains:

- `recipe_planks.tres` — 2 wood -> 1 planks, sawmill, 20 s.
- `recipe_firewood.tres` — 1 wood -> 2 firewood, splitter, 10 s.
- `recipe_flour.tres` — 2 food -> 1 flour, mill, 20 s.
- `recipe_bread.tres` — 1 flour + 1 wood -> 2 bread, bakery, 25 s.
- `recipe_bricks.tres` — 2 clay + 1 wood -> 2 bricks, brickworks, 30 s.

S10 industry chains:

- `recipe_iron.tres` — 2 iron_ore + 1 coal -> 2 iron, smelter, 30 s.
- `recipe_copper.tres` — 2 copper_ore + 1 coal -> 2 copper, smelter, 30 s.
- `recipe_leather.tres` — 3 raw_hide -> 2 leather, tannery, 25 s.
- `recipe_cloth.tres` — 2 raw_wool -> 1 cloth, weaver, 20 s.
- `recipe_linen.tres` — 2 flax -> 1 linen, weaver, 20 s.
- `recipe_tool_axe.tres` — 1 iron + 1 wood -> 1 tool_axe, blacksmith, 25 s.
- `recipe_tool_pickaxe.tres` — 1 iron + 1 wood -> 1 tool_pickaxe, blacksmith, 25 s.
- `recipe_tool_hoe.tres` — 1 iron + 1 wood -> 1 tool_hoe, blacksmith, 20 s.
- `recipe_tool_hammer.tres` — 1 iron + 1 wood -> 1 tool_hammer, blacksmith, 20 s.

## Conventions

- Inputs are consumed once when an order starts; outputs are created once when it completes.
- Market prices and yearly trader limits for clay, the processed goods, the industry goods and the forged tools live in `Market` (`scripts/economy/market.gd`).
- Tool outputs are durable item ids (`resources/items/tool_*.tres`), not bulk goods: selling them restocks the market shelf at the item's base price.
