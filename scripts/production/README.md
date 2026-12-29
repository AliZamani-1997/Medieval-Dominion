# scripts/production

Civilian workshop production (S8, Resource Economy §9–10, Closed Living Economy §11).

## Contents

- `workshop_recipe.gd` — `WorkshopRecipe` (`Resource`): recipe id, display name, workshop type, inputs, outputs, base duration.
- `production_manager.gd` — `ProductionManager` (`Node`): loads the recipes, runs five government workshops (sawmill, splitter, mill, bakery, brickworks), buys raw inputs from the trader, queues one order per workshop (inputs consumed once on start), advances orders in simulation seconds (0 while paused), completes with exact outputs (idempotent), sells stored goods to the trader within the yearly limits, keeps `production_records`, invariant check and save/load.

## Conventions

- A recipe never produces without consuming its inputs; outputs are created exactly once per completed order.
- Money moves only through `Treasury.transfer` (via `Market.buy_from_trader` / `sell_to_trader` with the `treasury` account); goods live in the workshop `store`.
- Orders advance with simulation time only, so pause and time scale are respected.
