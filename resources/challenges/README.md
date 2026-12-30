# resources/challenges

One `ChallengeDefinition` per challenge (Challenge System §4, §5). Loaded by `ChallengeManager` from this folder.

## Contents

- `food_shortage.tres` — Economic, simulation; responses: import food (30 coins + 8 food/household) or rationing; chains into economic pressure at Major; feeds survival failure at Critical.
- `severe_winter.tres` — Environmental, simulation; snow/snowstorm/heavy winter rain; response: distribute firewood (20 coins + 4 wood/household).
- `tool_shortage.tres` — Production & infrastructure, simulation; workers without a usable tool; response: buy tools (15 coins).
- `low_satisfaction.tres` — Social, simulation; households under 40 satisfaction; response: hold a festival (12 coins); chains into social unrest at Major.
- `predator_threat.tres` — Ecological, simulation; raised by wolf threat events; response: send the guard (10 coins).
- `economic_pressure.tres` — Economic chain child; response: emergency relief (15 coins + 4 food/household); chains into social unrest.
- `social_unrest.tres` — Social chain child; response: distribute alms (8 coins + 3 food/household).
- `bandit_raid.tres` — Military & security, random (weight 0.6, cooldown 4, population 8+); responses: pay the guard (20 coins) or ignore (severity +1).
- `trader_caravan.tres` — Economic, random, positive (weight 0.8, population 6+); response: trade (3 food + 2 wood/household).
- `bountiful_harvest.tres` — Environmental, random, positive (weight 0.7, summer/autumn, clear/cloudy); response: store the surplus (4 food/household).

## Conventions

- `category` must be one of the eight official categories; responses are `{id, label, cost, food_per_household, wood_per_household, severity_delta, resolve}`; costs are paid from the treasury to the external trader with ledger reason `challenge_response`.
- S12 fields: `regions` (allowed regions, empty = any; all current events are `village`), `conflicts` (definitions that cannot be active together — `bandit_raid` ↔ `trader_caravan`, `bountiful_harvest` → `food_shortage`), `affected_systems` (dashboard) and `suggestion` (dashboard advice). `max_concurrent` is enforced per definition.
- Random event chance per eligible season = `weight * 0.15 * difficulty.random_event_frequency`.
