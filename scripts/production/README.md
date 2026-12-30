# scripts/production

Civilian workshop production (S8, Resource Economy §9–10, Closed Living Economy §11; S10 industry chains).

## Contents

- `workshop_recipe.gd` — `WorkshopRecipe` (`Resource`): recipe id, display name, workshop type, inputs, outputs, base duration.
- `production_manager.gd` — `ProductionManager` (`Node`): loads the recipes, runs nine government workshops (sawmill, splitter, mill, bakery, brickworks, smelter, tannery, weaver, blacksmith), buys raw inputs from the trader (food, wood, stone, clay, iron ore, copper ore, coal, raw hide, raw wool, flax), queues one order per workshop (inputs consumed once on start), advances orders in simulation seconds (0 while paused), completes with exact outputs (idempotent), sells stored goods to the trader within the yearly limits, keeps `production_records`, invariant check and save/load. S10: forged tools are sold to the trader at their item base price and restock the market shelf (`item_stock`); `supply_military()` moves iron, leather, cloth (or wood/stone) into the military equipment store without coins.

## Conventions

- A recipe never produces without consuming its inputs; outputs are created exactly once per completed order.
- Money moves only through `Treasury.transfer` (via `Market.buy_from_trader` / `sell_to_trader` with the `treasury` account, or the tool sale in `_sell_tool`); goods live in the workshop `store`.
- Orders advance with simulation time only, so pause and time scale are respected.
- `recipe_ids()` lists recipes in workshop progression order (S8 workshops first, then the industry workshops, by id inside one workshop).
- `equipment` is an optional `EquipmentManager` reference; deliveries are internal transfers with no ledger entry.
