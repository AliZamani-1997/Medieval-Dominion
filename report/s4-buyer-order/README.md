# S4 — Households and first economy: buyer order (families → government → trader)

**Date:** 2026-12-30
**Status:** Completed — the last open S4 item (Society System §6 buyer order) implemented and tested
**Roadmap:** `docs/roadmap/New_Roadmap.md` S4 (households and first economy, M02a)
**Reported as:** `Stage: S4 — buyer order (other families, then government, then trader)`

## Requested

The owner asked to start S4. Everything else in S4 was already delivered by M01/M02 (houses and household forming, output formula, farm multipliers, rations, prices/fees/tax/wage, trader limits, starting values, loans, the first-year paper fixture); the open item was the buyer order of Society System §6: *"Buyers come in this order: other families, the government (building materials), then the trader."* Households sold surplus only to the trader and bought shortfalls only from the trader.

## Done

- **Surplus offers** (`PopulationManager._surplus_offers`): at the start of the settlement every household's surplus above its own reserve (2 seasons of food, winter firewood, 0 for stone) is offered for sale. Nothing is sold to the trader yet — wages are paid first so families can buy from each other with the season's income.
- **Buyer order, step 1 — other families** (`PopulationManager._family_purchase`, settlement step 4a):
  - A household that was short of food or firewood this season buys from the surplus other families offered above their reserve, at the fixed market price (food 1.00, wood 2.00), lowest household id first, skipping itself.
  - The buyer pays from its own account (after wages); money moves household → household through `Treasury.transfer` with ledger reason `family_purchase`. It never creates coins and cannot make an account negative.
  - The seller's stock drops by the sold units and its offer shrinks; its family-sale revenue counts as sale income (10% sales tax applies to family and trader sales together, and the income counts for recalled-loan repayment).
  - Partial purchases are allowed (limited by the buyer's money and the seller's offer); `summary["family_purchases"]` (units by good) and `summary["family_sales"]` (units by good) record the trade. `summary["purchases"]` keeps counting all food/wood bought to cover a shortfall (family + trader).
- **Buyer order, step 3 — the trader** (settlement step 4b): the trader buys the remaining offers within its yearly limits; sales tax (10%) and resource fees settle on the household's total sales revenue (family + trader). Remaining shortfalls are bought from the trader afterwards (step 4d) with the household's remaining money, as before.
- **Buyer order, step 2 — the government** (`PopulationManager._government_buy_materials`, used by `build_new_house`):
  - A new house still costs 40 wood + 20 stone (140.00 coins) + builder work and still needs the treasury to hold the full amount, but the treasury now buys the materials from the families' surplus above their reserve first (fixed market price, lowest household id first, usual 10% sales tax on the family sale, ledger `government_purchase` + `sales_tax`) and only the remainder from the trader (ledger `house_materials`).
  - Every purchase is recorded in `government_purchase_records` (new household id, units from families, units from trader, cost, tax; latest 200) and saved/loaded; older saves without the field load cleanly.
  - When families can supply everything, all 140.00 coins stay in the village (minus 14.00 tax back to the treasury → treasury net cost 126.00, family net +126.00); with no family surplus the purchase behaves exactly as before (140.00 to the trader).
- **Order change inside `process_season`**: wages → family purchases → trader sales, tax and fees → loan repayments → trader purchases for remaining shortfalls → spoilage / needs / household purchases (unchanged). All existing suites stay green, including the first-year paper fixture, the loan test (family sale revenue repays recalled loans) and the shortfall purchase test.
- **Tests**: `tests/test_s4_buyer_order.gd` (64 checks) registered in `tests/run_all.gd`.
- **Screenshot**: `screenshots/s4_buyer_order.png` — society panel and HUD after two seasons with one short household: toast "Neighbours first: 15 food bought from another family, 37 left for the trader" (`capture_screenshot.gd` flag `trade`).
- **Docs kept current:** `docs/PROGRESS.md`, folder READMEs (`scripts/society/`, `tests/`, `screenshots/`, `tools/`, `report/`), project memory.

## Verification

- **All 21 suites pass** (`tests/run_all.gd`): **3308 checks, 0 failures** — the previous 20 suites (3203 checks) unchanged plus `test_s4_buyer_order` 64 checks (and `test_s10_industry` grown to 303, `test_ui` to 132 for the same-session icon and copper work).
- `test_s4_buyer_order.gd` covers:
  - Family first: a household short 15 food with 50.00 wages buys all 15 from the neighbour's 30-food offer (ledger `family_purchase` 15.00 house_2 → house_1), only the remaining 15 goes to the trader, the seller keeps its 40-food reserve, seller balance 15.00 (30.00 sales, 3.00 tax, 12.00 fee), buyer 35.00, tax ledger equals the tax summary, village coins change only through the trader.
  - Family first, trader covers the rest: neighbour offers 10, buyer needs 20 → 10 family + 10 trader (`summary["purchases"]["food"] == 20`, `trader_sell` 10.00), seller keeps exactly its reserve, seller balance mixes family sale and wage (28.00).
  - Limited money: buyer with 3.00 buys 3 food from the family, the trader sells nothing, the shortfall still costs satisfaction.
  - Government first: 40 wood + 20 stone bought from family 1 (two `government_purchase` entries 140.00, tax 14.00, treasury net −126.00, family net +126.00, village coins unchanged, record `{household_id: 5, cost: 14000, tax: 1400, from_families: {wood: 40, stone: 20}}`); second house with no family surplus → all from the trader (`house_materials` 140.00); third house partial → 10 wood from family, 30 wood + 20 stone from trader, cost 140.00, tax 2.00.
  - Family sale income is taxed and repays a recalled loan: 20 food to the family + 20 to the trader = 40.00 income → tax 4.00, fee 12.00, half of income (20.00) repays the loan, principal 50.00 → 30.00, balance 4.00.
  - Determinism (same seed → same summaries and state) and save/load after two seasons finishing the year identically; `government_purchase_records` survive a round trip; an older save without the field loads cleanly.

## Not verified

- No human playtest of the new flow; the numbers are the rule's fixed prices and starting values.
- The government buys building materials only for new houses (`build_new_house`). Workshop raw-input purchases (workshop panel Buy button) and challenge relief purchases still go to the trader (documented decision below).

## Changed files

- New: `tests/test_s4_buyer_order.gd`, `tests/test_s4_buyer_order.gd.uid`, `report/s4-buyer-order/README.md`, `screenshots/s4_buyer_order.png`.
- Modified: `scripts/society/population_manager.gd` (offers, family purchase, government material purchase, order inside `process_season`, `government_purchase_records` save/load), `tools/capture_screenshot.gd` (`trade` flag), `tests/run_all.gd`, `tests/README.md`, `scripts/society/README.md`, `tools/README.md`, `screenshots/README.md`, `report/README.md`, `docs/PROGRESS.md` (owner-approved progress file), project memory.

## Decisions taken (recorded in docs/PROGRESS.md)

- Family-to-family and government purchases use the fixed market price and pay the usual 10% sales tax; the seller's family-sale revenue counts as sale income for tax and recalled-loan repayment.
- Settlement order: wages → family purchases → trader sales, tax and fees → loan repayments → trader purchases for remaining shortfalls. A household feeds itself from a neighbour's offer right after wages; the trader covers only what the neighbours could not supply.
- The government buys building materials (wood, stone) for a new house from the families' surplus above reserve first and only the remainder from the trader; the total house cost (140.00 coins) and the "treasury must hold the full amount" check are unchanged. Workshop raw-input buys and challenge relief purchases remain trader purchases.
- `summary["purchases"]` still counts every unit bought to cover a shortfall (family + trader); `family_purchases` / `family_sales` break out the family part.

## Decisions I need from the owner

- Adopt §11/§12 of the Character Behaviour System (age curve, born/earned split, growth table) now or later?
- Next stage: S12 full challenge system, S5 200-season gate, S13 terrain/benchmarks, S14 tutorial/export, or the remaining behaviour-rule items.
