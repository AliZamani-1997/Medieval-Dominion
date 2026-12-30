# S10 — Equipment and industry (industry chains)

**Date:** 2026-12-30
**Status:** Completed — iron/copper smelting, leather, cloth and linen, forged tools, armoury delivery; equipment core was already delivered by M04; follow-up: copper is consumed by equipment (kettle hat)
**Roadmap:** `docs/roadmap/New_Roadmap.md` S10 (Resource Economy stage 4: iron and copper production, tools, leather and textiles)
**Reported as:** `Stage: S10 — industry chains (iron/copper, leather, textiles, tools)`

## Requested

Continue with the next open stage. S11 (behaviour §5–§6) and the icon set were finished; S10 still lacked the industry chains: the equipment definitions, instances, slots, ownership, loadouts, templates, attribute effects and workshop production already existed from M04, but iron, copper, leather and cloth could only be bought from the trader as raw materials, tools were never produced and there were no copper or linen goods.

## Done

- **Market goods** (`scripts/economy/market.gd`):
  - New raw inputs (bought from the trader): `iron_ore` 2.00, `copper_ore` 2.00, `coal` 1.00, `raw_hide` 1.00, `raw_wool` 1.00, `flax` 1.00.
  - New processed goods: `iron` 5.00, `copper` 5.00, `leather` 2.50, `cloth` 3.00, `linen` 3.50. The prices of `iron`, `leather` and `cloth` equal `EquipmentManager.MATERIAL_PRICES`, so the armoury buys the same material at the same price the trader charges.
  - Yearly trader limits: iron_ore 60, copper_ore 40, coal 80, raw_hide 60, raw_wool 60, flax 40, iron 50, copper 30, leather 50, cloth 40, linen 40, and 20 each for the four forged tools (`tool_axe`, `tool_pickaxe`, `tool_hoe`, `tool_hammer`).
  - `trader_bought` is now built from `TRADER_LIMITS` in `_init` (one zero counter per limit) instead of a second hand-written dictionary, so a limit can never miss its yearly counter; old saves still load (missing keys default through `.get(good, 0.0)`).
- **Nine new `WorkshopRecipe` resources** (`resources/production/recipes/`):
  - `recipe_iron` — Smelt Iron, smelter: 2 iron_ore + 1 coal → 2 iron, 30 s.
  - `recipe_copper` — Smelt Copper, smelter: 2 copper_ore + 1 coal → 2 copper, 30 s.
  - `recipe_leather` — Tan Leather, tannery: 3 raw_hide → 2 leather, 25 s.
  - `recipe_cloth` — Weave Cloth, weaver: 2 raw_wool → 1 cloth, 20 s.
  - `recipe_linen` — Weave Linen, weaver: 2 flax → 1 linen, 20 s.
  - `recipe_tool_axe` — Forge Axe, blacksmith: 1 iron + 1 wood → 1 tool_axe, 25 s.
  - `recipe_tool_pickaxe` — Forge Pickaxe, blacksmith: 1 iron + 1 wood → 1 tool_pickaxe, 25 s.
  - `recipe_tool_hoe` — Forge Hoe, blacksmith: 1 iron + 1 wood → 1 tool_hoe, 20 s.
  - `recipe_tool_hammer` — Forge Hammer, blacksmith: 1 iron + 1 wood → 1 tool_hammer, 20 s.
  - Every material recipe adds value at market prices (iron 5.00 → 10.00, copper 5.00 → 10.00, leather 3.00 → 5.00, cloth 2.00 → 3.00, linen 2.00 → 3.50). A tool costs 2.50 (one smelted iron from 2 iron_ore + 1 coal) + 2.00 wood = 4.50 and sells at its base price (axe 7.00, pickaxe 7.00, hoe 6.00, hammer 6.50).
- **`ProductionManager`** (`scripts/production/production_manager.gd`):
  - `WORKSHOP_TYPES` grew to nine: sawmill, splitter, mill, bakery, brickworks, **smelter, tannery, weaver, blacksmith**; `RAW_INPUTS` grew with iron_ore, copper_ore, coal, raw_hide, raw_wool, flax.
  - `recipe_ids()` now lists recipes in workshop progression order (S8 workshops first, then the industry workshops, by id inside a workshop) instead of an unstable `StringName` sort, so the panel and tests always see the same order.
  - `raw_input_cost(recipe_id)` (what Buy can actually purchase for one run) and `needs_raw_inputs(recipe_id)`; `input_cost()` still reports the full market value of a run's inputs.
  - Tools: `is_tool_good(good)` recognises the four durable tool items; `sell_output(good, amount)` dispatches them to `_sell_tool()`, which sells to the trader at the `ItemDefinition.base_price` within the yearly limit, logs `trader_buy`, and adds the sold units to `market.item_stock` so households can buy the forged tools from the shelf (the same units, never a second tool).
  - Armoury bridge: `equipment` reference, `can_supply_military(good)` and `supply_military(good, amount)` move wood, stone, iron, leather or cloth from the civilian workshop store into the `EquipmentManager` store with no ledger entry — the same units change hands, no coins and no new goods.
  - Save/load unchanged in shape: the four new workshops are saved in `workshop_order`; an older save without those keys loads them free.
- **UI** (`scripts/ui/production_panel.gd`, `scripts/ui/item_icon_catalog.gd`, `scripts/main.gd`):
  - `ProductionPanel`: 24 store chips (old nine plus iron ore, copper ore, coal, raw hide, raw wool, flax, iron, copper, leather, cloth, linen and the four tools), the recipe list in a `ScrollContainer` (`RecipeScroll`, 332 px) so all fourteen rows fit a 720p viewport, full-colour item icons for the new goods and the tool items, a **Deliver** button on iron/leather/cloth rows (hidden when no armoury is attached), and per-recipe status: `idle`, `%` only on the recipe that is actually running, `busy` on the other recipe of the same workshop (e.g. copper while the smelter smelts iron). Buy shows the raw input cost only (e.g. wood 2.00 for an axe) and disables when no raw input is missing.
  - `ItemIconCatalog`: eight new good slugs (`iron_ore`, `copper_ore`, `coal`, `raw_hide`, `raw_wool`, `flax`, `copper` → `copper_ingot`, `linen`), plus decorative rarity entries for the new goods and tools. All 233 owner icons already covered these ids; no new icon was requested.
  - `main.gd`: `production.equipment = military.equipment` after the production manager is created.
  - `tools/capture_screenshot.gd`: new `industry` flag (smelt iron, tan leather, weave cloth, forge an axe, second iron run, 5 s into the orders, workshop panel scrolled to the industry rows).
- **Tests**: `tests/test_s10_industry.gd` (277 checks) registered in `tests/run_all.gd`; `tests/test_production.gd` updated for 14 recipes / 9 workshops / 14 panel rows and skips tool outputs in its market-price value-add loop (tools are checked against the smelting cost in the new suite). 128 checks.
- **Screenshot**: `screenshots/s10_industry.png` — workshop panel with the new store chips, smelter busy on copper while iron runs at 17 %, leather 2 and cloth 1 in the store with Sell/Deliver, and Forge Axe at 20 %.

## Verification

- At the time of this stage: **all 20 suites passed** (`tests/run_all.gd`), **3203 checks, 0 failures** — the previous 19 suites (2906 checks) stayed green; `test_production` 128 (was 123); `test_s10_industry` 277. After the copper follow-up and the icon-source change the same suite runs 303 checks (all 21 suites, 3308 checks, 0 failures).
- Main scene and main menu run headless without script errors; the screenshot was captured with the real renderer and inspected.
- `test_s10_industry.gd` covers:
  - Data: all 9 recipes load with the documented workshop, inputs, outputs and duration; 9 workshop types; the six raw industry goods are buyable raw inputs while iron, copper and processed goods are refused by `buy_input`; every price and yearly limit matches; `trader_bought` has one counter per limit; iron/leather/cloth prices equal the armoury material prices; value added for the five material recipes; tool recipes profit over the smelting cost; icons exist for every new good and tool.
  - Iron and copper: buy 2 ore + 1 coal (5.00) → order consumes exactly 2 ore + 1 coal once → 29.9 s not done → 30 s exactly 2 iron → 100 s more produces nothing → sell 2 iron for 10.00 → treasury nets +5.00 → ledger `trader_buy`; the busy smelter refuses both an iron and a copper order; copper chain 2 copper for 10.00; yearly limit: after the 2 iron sold, 48 remain, 60 stored → 48 sold, 12 stay, second sale 0.
  - Leather and textiles: 3 raw_hide (3.00) → 24.9 s no leather → 25 s exactly 2 leather → never twice → sell 5.00; cloth 2 raw_wool (2.00) → 20 s exactly 1 cloth → 3.00; linen 2 flax (2.00) → 20 s exactly 1 linen → 3.50; the busy weaver refuses a second textile order; treasury nets +2.50.
  - Tools: ore + coal → 2 iron; 2 wood (4.00); 1 iron + 1 wood consumed once; busy blacksmith refuses a second tool order; 24.9 s no axe → 25 s exactly 1 axe → never twice; selling the axe pays 7.00, adds one axe to the market shelf and counts the yearly tool counter; household 1 buys that axe from the shelf as exactly one new item instance and pays 7.00; hoe yearly limit 20 (30 stored → 20 sold for 12.00, 10 stay, shelf +20, second sale 0); treasury nets +2.00 on the axe chain.
  - Armoury bridge: 2 smelted iron delivered → workshop store 0, armoury store +2, treasury and ledger unchanged; empty store, non-materials, zero and negative amounts refused; the armoury starts a spear job (2 wood + 1 iron), consumes exactly 1 delivered iron and completes once; without an attached armoury nothing moves and no Deliver is offered.
  - Save/load: smelter and tannery running mid-order survive JSON; 14 s completes neither; +1 s completes the smelter (2 iron) only; +5 s completes the tannery (2 leather); 100 s more produces nothing; invariants hold; an old save without the four new workshop keys loads them free and can start an iron order.
  - Panel: 14 rows; iron row has Buy/Start/Sell/Deliver; Buy shows 5.00 and buys 2 ore + 1 coal; Start runs the order; status 50 % → idle; copper row shows `busy` during the iron run and `idle` after; Sell 2 / Deliver 2; Deliver moves 2 iron to the armoury store and disables; planks row has no visible Deliver; tool row Buy shows 2.00 (wood only), Start stays disabled without iron, enables once iron is in the store, and Sell restocks the market shelf.

## Follow-up (same day) — copper is used for equipment: the kettle hat

The owner decided copper is not only a trade good but is consumed by equipment. Added without touching existing equipment:

- **New equipment definition** `helmet_kettle` (`resources/equipment/helmet_kettle.tres`): "Kettle Hat", category `head_armor`, slot `HEAD`, tag `helmet`, protection 9, mobility −0.01, value 7.50, durability 95, wear 2.2/season, repaired with 1 iron per step, repair profile `repair_helmet_kettle`, salvage profile `salvage_helmet_kettle`.
- **New recipe** `recipe_helmet_kettle` (`resources/equipment/recipes/recipe_helmet_kettle.tres`): 1 iron + 1 copper → 1 kettle hat, metalworking, 35 s, same quality profile as the other equipment recipes.
- **New salvage recipe** `salvage_helmet_kettle`: returns 1 iron at full condition (the copper brim is not recovered).
- **New combat armour profile** `kettle_hat` (`resources/military/combat/armor/armor_kettle_hat.tres`): slot `HEAD`, protection 0.09, speed penalty 0.01, `definition_ids` = [`helmet_kettle`]; the combat catalog now has 8 armour profiles (6 body + helmet + kettle hat).
- **Copper as armoury material**: `EquipmentManager.MATERIAL_PRICES["copper"] = 500` (5.00, equal to the market price) and `copper` added to the armoury store (starting 6 in `MilitaryManager.STARTING_STORE`), so the civilian smelter's copper can be delivered to the armoury with the existing `supply_military("copper", …)` bridge (the Smelt Copper row now shows a Deliver button) or bought with the armoury's +5 button (`MilitaryPanel.MATERIALS` gained `copper`).
- **Shelf and icons**: `Market.ITEM_STOCK_DEFAULT["helmet_kettle"] = 4`; `ItemIconCatalog.EQUIPMENT_SLUGS[&"helmet_kettle"] = "kettle_hat"` (the owner's `kettle_hat.svg` icon) and rarity level 3.
- **Tests**: `tests/test_s10_industry.gd` gained `test_copper_equipment` (26 checks → 303 total): definition/recipe/salvage/shelf/icon data, copper delivered from the civilian smelter to the armoury, the job consumes 1 iron + 1 copper once and completes exactly one kettle hat after 35 s (never twice), `CombatManager.gear_for` counts the carried kettle hat as a helmet with 0.09 protection and 0.01 speed penalty, salvage returns 1 iron and no copper once. `tests/test_military.gd` counts updated to 10 definitions / 10 recipes / 10 salvage recipes (421 checks) and `tests/test_s11_combat_training.gd` to 8 armour profiles (317 checks).

## Not verified

- Balance of the new prices, trader limits, durations and tool margins is starting data; no human playtest.
- No new visual buildings for the smelter, tannery, weaver or blacksmith in the village scene — the workshops are panel-level production like S8.
- Glass, lime, sand, leather/wool from live animals and the remaining Resource stage 4 items are not built; copper is consumed only by the kettle hat recipe.

## Changed files

- New: `resources/production/recipes/recipe_{iron,copper,leather,cloth,linen,tool_axe,tool_pickaxe,tool_hoe,tool_hammer}.tres`, `tests/test_s10_industry.gd`, `tests/test_s10_industry.gd.uid`, `report/s10-industry/README.md`, `screenshots/s10_industry.png`.
- Modified: `scripts/economy/market.gd`, `scripts/production/production_manager.gd`, `scripts/ui/production_panel.gd`, `scripts/ui/item_icon_catalog.gd`, `scripts/main.gd`, `tools/capture_screenshot.gd`, `tests/run_all.gd`, `tests/test_production.gd`, `tests/README.md`, `scripts/production/README.md`, `scripts/economy/README.md`, `scripts/ui/README.md`, `scripts/README.md`, `resources/production/README.md`, `resources/production/recipes/README.md`, `tools/README.md`, `screenshots/README.md`, `report/README.md`, `docs/PROGRESS.md` (owner-approved progress file), project memory.
- Follow-up new: `resources/equipment/helmet_kettle.tres`, `resources/equipment/recipes/recipe_helmet_kettle.tres`, `resources/equipment/salvage/salvage_helmet_kettle.tres`, `resources/military/combat/armor/armor_kettle_hat.tres`. Follow-up modified: `scripts/military/equipment/equipment_manager.gd`, `scripts/military/military_manager.gd`, `scripts/economy/market.gd`, `scripts/ui/item_icon_catalog.gd`, `scripts/ui/military_panel.gd`, `scripts/ui/ui_icons.gd`, `tests/test_s10_industry.gd`, `tests/test_military.gd`, `tests/test_s11_combat_training.gd`, `resources/equipment/README.md`, `resources/equipment/recipes/README.md`, `resources/equipment/salvage/README.md`, `resources/military/README.md`, `scripts/military/equipment/README.md`, `scripts/military/README.md`.

## Decisions taken (recorded in docs/PROGRESS.md)

- Market prices of iron, leather and cloth equal the armoury material prices (5.00 / 2.50 / 3.00); smelting iron from 2 iron_ore + 1 coal costs 2.50 per ingot, so producing materials in the civilian workshops is the cheaper route and the armoury's Buy button stays as a fallback.
- The smelter makes either iron or copper (one order per workshop at a time); copper ingots are a trade good for now.
- Forged tools are durable items, not bulk goods: the trader buys them at the `ItemDefinition` base price within a yearly limit of 20 each and puts the same units on the market shelf (`item_stock`), where households buy them through the normal `household_buy_item` path. At the trader's iron price a tool is break-even; with smelted iron the chain profits.
- Delivering materials to the armoury is an internal transfer (same units, no ledger entry, no coins).

## Decisions I need from the owner

- Adopt §11/§12 of the Character Behaviour System (age curve, born/earned split, growth table) now or later?
- Next stage: S12 full challenge system (Challenge System phases 3–7, §16 checklist), S5 200-season gate + S4 buyer order, S13 terrain/benchmark scenes, S14 tutorial/export, or remaining behaviour-rule items (character card UI, friendships/heirlooms/festivals).
- Copper now feeds the kettle hat equipment recipe (owner decision); whether more copper recipes (buckles, pots, bronze fittings) should follow.
