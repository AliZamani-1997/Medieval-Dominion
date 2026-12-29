# scripts/economy

Money and market code (Society System §6, Closed Living Economy currency invariants).

## Contents

- `treasury.gd` — `Treasury`: accounts (`treasury`, `house_<id>`, external `trader`), single `transfer(from, to, amount, reason)` in integer hundredths, ledger log; emits `EventBus.money_transferred` for every accepted transfer.
- `market.gd` — `Market`: fixed prices (food 1, wood 2, stone 3; S8 goods: clay 1, planks 6, firewood 2, flour 4, bread 4, bricks 4), yearly trader limits (food/wood/stone 200/100/80 plus limits for clay and the processed goods), finite shelf stock for manufactured goods (`item_stock`, `take_item` / `return_item`), sell to trader and buy from trader.

## Conventions

- Internal transfers never create money; only the trader (external account) adds coins.
- No account except `trader` may go negative.
