# S5 — Generations: 200-season gate and inheritance accounting

**Date:** 2026-12-30
**Status:** Completed — the S5 gate (200-season auto-player run with no invariant failure, inheritance keeps every hundredth) and the remaining S5 checklist items are tested; two estate gaps closed
**Roadmap:** `docs/roadmap/New_Roadmap.md` S5 (Generations, M02b; Family and Generational System §10–§12, §15)
**Reported as:** `Stage: S5 — generations gate (200 seasons, inheritance every hundredth)`

## Requested

Continue with the next open stage. S5 (aging, life stages, youth apprenticeship, conception, birth, inheritance, orphans, death, newcomers, the 200-season gate) was delivered by M02; the open evidence was the gate itself: the long-run test ran 110 of the asked 200 seasons, and two estate details of Family System §12 were not implemented.

## Done

- **Estate gaps closed** (`scripts/society/population_manager.gd`):
  - `_settle_estate()` now inherits the private food and fuel reserves too (Family System §12): while dependent children still live in the home the stock stays there for their support; when no resident remains it is split equally among the heirs (the first heir by PersonID takes the float remainder); no heirs → the household closes and the stock is cleared with the home. Stock inheritance also runs when the estate has no coins (the function no longer returns early on an empty purse).
  - `_close_household()` writes off any loan left beyond the estate when the last residents are gone (`loans.erase(household_id)`, counted in `summary["debts_written_off"]`): a closed household has no residents, assets or open loans, and debt is never inherited.
- **New gate suite** `tests/test_s5_generations_gate.gd` (334 checks) registered in `tests/run_all.gd`:
  - **200-season auto-player run** (seed 11, the same simple auto-player as M02: assign jobs, pair adults, build houses): invariants checked every 10 seasons and at the end; every season checked for coin conservation (village delta = minus trader delta), non-negative household stocks, and inheritance ledger totals equal to the inheritance summary; the run reaches 6 generations (depth 6), peaks at 162 people, records 265 births, 209 deaths, 39 newcomer families and 4 closed households, and ends with 142 living people in 42 households and the treasury at 96.16 coins.
  - **Save/load continuation**: a snapshot taken at season 150 is loaded into a fresh society that plays seasons 151–200 alongside the original; every summary (treasury, household coins, population, births, deaths, arrivals, inheritances, inheritance to treasury, fees, tax, wages, closed households) matches for all 50 seasons, and the end state matches (population, households, accounts, closed households, family tree size) with all invariants holding.
  - **Determinism**: two fresh societies with seed 31 run 40 seasons with the auto-player and end with identical summaries and identical state JSON.
  - **Inheritance keeps every hundredth**: 100.01 coins among four heirs (two sons, a daughter and a minor at home) → 25.01 to the oldest (lowest PersonID), 25.00 to each other child, 25.00 stays in the family home for the minor; three ledger transfers of 75.01 plus the home share equal the estate exactly; no money is created; daughters and sons receive equal shares. Debts are paid before the split (130.00 with a 30.00 loan → 100.00 split 50/50). Debt beyond assets (50.00 loan, 10.00 estate) → the estate pays 10.00, nothing is inherited, the household closes and the remaining debt is written off and recorded. A sole heir inherits the 60 food, 20 wood and 30.00 of the empty home; a childless couple's 50.00 goes to the treasury and the house becomes vacant.
  - **S5 checklist**: life stages and aging (age factor 0 for 0–13, 0.5 for 14–17 apprentices, 1.0 for 18–54, 0.7 for 55+; a 13-year-old cannot be assigned a job, a 14-year-old can; an apprentice produces half an adult, full output at 18, 0.7 at 60; everyone ages one year per season); new households take 20% of family savings (coins, food and wood, ledger `starting_support`, stone stays, coins conserved); death chance from 55 at (age − 54)% per season (55: 1%, 65: 11%, 70: 16%, 80: 26%) with hunger +5%, winter cold +5% (a spring wood shortage adds nothing), healer −2% and poor health +6% (age 70 + hunger + winter cold + health 50 = 32%); kinship check (parent–child, siblings, first cousins are close kin, unrelated people are not; cousins cannot partner); newcomers only into a vacant house and only when average satisfaction is 60 or more (none in 10 tries at 50, one arrives within 30 tries at 70, two adults aged 18–30, partners, starting stock 30 food / 8 wood, house level kept).
- **Docs kept current:** `docs/PROGRESS.md`, `tests/README.md`, `scripts/society/README.md`, `report/README.md`, project memory.

## Verification

- **All 22 suites pass** (`tests/run_all.gd`): **3642 checks, 0 failures** — the previous 21 suites (3308 checks) stay green, plus `test_s5_generations_gate` 334 checks (the gate run takes about 13 s).
- `tests/test_family.gd` (110-season M02 run, 100 checks) still passes with the estate changes.
- Main scene and main menu were not touched by this stage.

## Not verified

- No human playtest; the 200-season run uses the rule's simple auto-player (jobs, pairing, houses) and the starting balance values.
- The S5 gate does not exercise loans during the long run (the auto-player never lends); loans, recall and repayment are covered by `test_family.gd` and `test_s4_buyer_order.gd`.
- Elder output still uses the 0.7 factor; Character Behaviour System §11 (age curve) / §12 (growth) remain an owner decision.

## Changed files

- New: `tests/test_s5_generations_gate.gd`, `tests/test_s5_generations_gate.gd.uid`, `report/s5-generations-gate/README.md`.
- Modified: `scripts/society/population_manager.gd` (`_settle_estate` stock inheritance and early-return removal, `_close_household` loan write-off), `tests/run_all.gd`, `tests/README.md`, `scripts/society/README.md`, `report/README.md`, `docs/PROGRESS.md` (owner-approved progress file), project memory.

## Decisions taken (recorded in docs/PROGRESS.md)

- Estate settlement: coins are split equally among all living children (remainder hundredths one each by ascending PersonID; minor's share stays in the family home); private food and fuel reserves stay in the home while dependent children live there and are otherwise split equally among the heirs; no heirs → coins to the treasury and the home closes; debts are paid from the estate first and any remainder beyond the assets is written off when the household closes (never inherited), recorded as `debts_written_off`.
- The S5 gate is a dedicated 200-season suite (`test_s5_generations_gate.gd`); the older 110-season M02 run in `test_family.gd` stays as a quicker regression.

## Decisions I need from the owner

- Adopt §11/§12 of the Character Behaviour System (age curve, born/earned split, growth table) now or later?
- Next stage: S12 full challenge system, S13 terrain/benchmarks, S14 tutorial/export, or the remaining behaviour-rule items.
