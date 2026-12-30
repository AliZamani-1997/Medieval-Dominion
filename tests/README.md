# tests

Headless GDScript rule checks (run with `--headless --script`).

## Contents

- `run_all.gd` — headless runner (S0): runs every suite below in its own Godot process, prints one `SUITE` line per suite and a `SUMMARY` line, exits 1 if any suite fails.
- `test_foundations.gd` — S2 gate checks: simulation clock (pause, speed, season end, year rollover), stable unique IDs and seeded RNG determinism, ledger conservation (internal transfers create no money, no account negative without credit, village + trader total constant across seasons), central `EventBus` events, save versioning/migration hook, and save → load → save identical data (plus byte-identical second cycle and matching next season). 47 checks.
- `test_founders_jobs.gd` — S3 gate checks: coin accounts instead of a single Gold value, eight founders across 30 seeds (ages 18–25, born-with 20–80 plus male +5 strength, literacy 0–40, knowledge 10–40, religiousness 0–100), Worker bodies linked to `person_id` with walk speed `1.7 × (0.8 + Speed/250)`, five JobDefinition resources (outputs, products, state resources, wages, tools, weights), star-rated assignment panel rows, and the gate flow in the main scene (assign all eight through the panel → walk → work with job clips → season → save → change → load restores assignments, skill and bodies). 90 checks.
- `test_services.gd` — S6 checks: service costs and treasury → trader payments, refusals (already open, unknown, insufficient treasury), service flags through save/load, satisfaction modifiers (devout without church −10, school +5, healer +5, church removes the devout penalty), healer death-chance reduction, school literacy/knowledge, home literacy from a literate guardian, work knowledge, apprentice double skill gain, church religiousness drift from age 6, optional goals 20 then 50. 44 checks.
- `test_household_depth.gd` — S7 gate checks: the 14 scenarios of Closed Living Economy §23.5 (daily meals without duplication, packed food eaten at work, buy clothing, assign clothing stays one owned item, tool durability with household ownership and missing-tool effect, workshop buys inputs → produces → sells to a household, no purchase without money or stock, surplus stays unsold without a buyer, spoiled food removed and recorded, winter fuel shortage lowers satisfaction, money alone is not a high living standard, internal trade keeps currency constant, save/load preserves balances/inventory/custody, seasonal reconciliation does not double-charge) plus partial ration shortage, packed-food save mid-day and storage capacity. 109 checks.
- `test_production.gd` — S8 checks: five data-driven `WorkshopRecipe` resources (planks, firewood, flour, bread, bricks) with market prices, trader limits and value added; input purchase from the trader, order queueing (single input consumption, busy workshop refusal, single output creation, zero delta while paused), trader-limited sales, buying missing inputs for a run, save/load mid-order, the workshop panel (Buy/Start/Sell buttons and progress label), and the S8 gate: day-run (near) and settlement-only (off-screen) households give identical results after 8 seasons, in a short-stock season and in a mixed village. 123 checks.
- `test_needs_housing.gd` — S8 part 2 checks: house condition decay (0.02 spring, 0.03 winter, +0.01 overcrowded), `repair_house()` (1 wood + 5.00 coins → +0.15, capped, ledger `house_repair`, recorded, refused without wood/coins), automatic priority-3 maintenance below 0.75, housing score (condition/space/level/fixtures/storage) and its role in tiers 3/4/5, well-fed needs baseline (work factor 1.0, warmth ≈ 99.8, fatigue 12.5/5, social 73.75, personal satisfaction formula) and quality-of-life indicators, hunger growth through short seasons, work-factor curve, hunger 80 output cut integration, partial-ration hunger 25, winter/autumn warmth losses with and without fuel/clothing, church and lone-living social targets, health decay/recovery (healer +2), poor-health death risk (11% → 17% at age 65), full daily routine (evening meal, worker rest, shopper, worship, chores, socialising, no double meal), visual market/church targets, save/load of needs/condition/repair records, visible vs off-screen equivalence over 6 seasons, determinism, and the society panel housing/needs display. 148 checks.
- `test_society.gd` — M01 Society checks: woodcutter formula example, founder setup, job assignment/fit, first-year table (436 coins from trader, treasury +44.4), season-loop invariants (currency, stocks, trader limits, ledger, partner age, single job). 315 checks.
- `test_family.gd` — M02 family checks: aging and skill growth, conception conditions, birth and religiousness formula, partnership rules (age, kin, religiousness gap), equal inheritance and orphan guardians, loans and repayment, 110-season three-generation run with the family invariants, JSON save/load round-trip. 100 checks.
- `test_economy.gd` — M03 closed living economy checks: currency conservation and external trade, market stock requirement, clothing slots and equip rules, tool custody and efficiency, goods transfers, wear and repair, daily schedule and single seasonal consumption, purchase priority, living-standard tiers, satisfaction from conditions, JSON save/load of items. 90 checks.
- `test_military.gd` — M04 soldier and equipment checks: equipment core (unique ids, ownership vs custody, slots), templates/loadouts (preview, confirm, no silent overwrite, missing slots), performance model (equipment and condition affect only relevant derived values), workshop production (real inputs, quality, workers, pause/time scale, single output), citizen equipment and militia (ownership retained, compensation ledger), durability/wear and repair (materials, fee, max-durability loss, single application), battlefield recovery and salvage (no duplication, ownership policy), soldier identity/lifecycle (no second person, one active profile, leave, discharge, retirement, re-enlistment), wages/morale/promotion/death hooks, skills/roles/training (eligibility reasons, idempotent rewards, readiness states), season integration (recruiting a woodcutter lowers wood output; militia work factor), JSON save/load round-trip and post-load double-apply guards. 421 checks.
- `test_ui.gd` — M07/M05 interface checks: icon catalog/folder parity (62 icons) and id→icon maps, theme variations and colors, settings ConfigFile round-trip (speed, fullscreen, FPS, graphics quality), main menu buttons/signals/settings card/Continue state, HUD chips/weather chip/time controls/toast/tab state, society and military panel rows and commands, pause menu signals and Esc layering, tooltip coverage of icon-only buttons, and the main scene flow (exclusive tabs incl. challenges, Esc pause, save → recruit → load, continue via `GameSession`). 117 checks.
- `test_visuals.gd` — M08 living-village checks: 10 character GLBs load with `idle`/`walk` and job/guard clips, one worker body per living person at their household door, model selection by sex/job/service/child age, job work animations, daily routine movement (travel → workplace → work clip, meals at home, hidden while sleeping), walking speed formula, on-duty soldiers at separate guard-post spots and leave sending them home, death/departure removal, reset and save/load rebuild, and the main scene showing all eight founders with live model swaps. 109 checks.
- `test_animals.gd` — M05 Animal System checks: species definitions and model GLBs, unique identities, life stages, attribute variation, hunting yields/records/one-time processing, breeding seasons and gestation, births with parent ids and fresh ids, idempotent seasons, bounded growth, natural mortality, background populations with growth credit, promotion/demotion preserving totals, taming and domestication keeping identity, husbandry products (food/wool) and wolf threat events, JSON save/load. 69 checks.
- `test_weather.gd` — M05 weather checks: seven weather types and modifier profiles, seasonal weights, snow/wetness accumulation and melting, idempotent season rolls, determinism by seed, invalid type handling, signal emission, save/load round-trip. 23 checks.
- `test_challenges.gd` — M05 Challenge System checks: definitions/categories/responses, simulation detection (food shortage, severe winter, tool shortage, low satisfaction, predator threat), dynamic severity and automatic resolution, random-event eligibility/cooldowns/concurrency, responses through the treasury ledger (paid once, insufficient funds, unknown responses), dependency chains with cycle guard and max depth, configurable failure categories with grace periods, recovery and no-game-over mode, difficulty profile, deterministic replay and idempotent save/load. 85 checks.
- `test_assets.gd` — S1 asset pipeline checks: every curated building loads with 10 or fewer saved materials and within its level triangle budget, each has a `_LOD1` proxy (4 or fewer materials, at most a third of the triangles), `StageBuilder.spawn_model` adds a static collision box, a navigation obstacle and LOD distance ranges to buildings only (crops stay plain models). 254 checks.

## Run

All suites at once (about 35 s):

```
godot --headless --path . --script res://tests/run_all.gd
```

One suite at a time:

```
godot --headless --path . --script res://tests/test_foundations.gd
godot --headless --path . --script res://tests/test_founders_jobs.gd
godot --headless --path . --script res://tests/test_society.gd
godot --headless --path . --script res://tests/test_family.gd
godot --headless --path . --script res://tests/test_economy.gd
godot --headless --path . --script res://tests/test_military.gd
godot --headless --path . --script res://tests/test_ui.gd
godot --headless --path . --script res://tests/test_visuals.gd
godot --headless --path . --script res://tests/test_animals.gd
godot --headless --path . --script res://tests/test_weather.gd
godot --headless --path . --script res://tests/test_challenges.gd
godot --headless --path . --script res://tests/test_assets.gd
godot --headless --path . --script res://tests/test_services.gd
godot --headless --path . --script res://tests/test_household_depth.gd
godot --headless --path . --script res://tests/test_production.gd
godot --headless --path . --script res://tests/test_needs_housing.gd
```

Exit code 0 when all checks pass; prints `RESULT checks=N failures=0`.
