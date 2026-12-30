# scripts/economy

Money and market code (Society System §6, Closed Living Economy currency invariants).

## Contents

- `treasury.gd` — `Treasury`: accounts (`treasury`, `house_<id>`, external `trader`), single `transfer(from, to, amount, reason)` in integer hundredths, ledger log; emits `EventBus.money_transferred` for every accepted transfer.
- `market.gd` — `Market`: fixed prices (food 1, wood 2, stone 3; S8 goods: clay 1, planks 6, firewood 2, flour 4, bread 4, bricks 4; S10 industry goods: iron ore 2, copper ore 2, coal 1, raw hide 1, raw wool 1, flax 1, iron 5, copper 5, leather 2.5, cloth 3, linen 3.5), yearly trader limits for every priced good plus the four forged tools (20 each), finite shelf stock for manufactured goods (`item_stock`, `take_item` / `return_item`), sell to trader and buy from trader. `trader_bought` has one zero counter per entry in `TRADER_LIMITS`.

## Conventions

- Internal transfers never create money; only the trader (external account) adds coins.
- No account except `trader` may go negative.
- Iron, leather and cloth prices equal `EquipmentManager.MATERIAL_PRICES` so the armoury and the market value those materials identically.
