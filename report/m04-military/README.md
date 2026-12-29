# M04 — Military: soldiers, equipment and militia

**Date:** 2026-12-29
**Status:** Completed

## Requested

Proceed to the next roadmap milestone ("خب بریم مرحله بعدی"): **M04 — Military** from `docs/roadmap/Roadmap.md`, following `medieval-rule-soldier-system` and `medieval-rule-military-equipment-production`.

## Done

- **Soldier System** (`scripts/military/military_manager.gd`, `scripts/military/soldiers/`):
  - `SoldierServiceProfile` attached to an existing Society `person_id` (never a second person record), with explicit validated transitions (`RECRUITMENT_PENDING → ACTIVE_PROFESSIONAL → ON_LEAVE / TEMPORARILY_UNAVAILABLE → DISCHARGED / RETIRED / DIED`; `MOBILIZATION_PENDING → ACTIVE_MILITIA → DEMOBILIZED`), unique history event ids and one active profile per person.
  - Professional recruitment (budget and eligibility validation, civilian job released and restored on discharge/retirement) and citizen militia mobilization (civilian job, household and family preserved; civilian work factor 0.5 while mobilized; compensation `seasons * 15 coins` settled once on demobilization/death).
  - Military attributes, temporary conditions, morale/discipline/fatigue/readiness evaluation, rank promotion, leave (half wage), temporary unavailability, death and household-departure hooks.
  - Military skills (7 `SkillDefinition`s, bounded levels, XP curve), 6 configurable roles with eligibility evaluation (missing skill/equipment/service-type/readiness reasons + suitability), 6 training programs with simulation-time sessions, pause/resume/cancel, external-trader cost ledger entry and idempotent completion rewards.
  - `SoldierPerformanceCalculator` (formula version 1): derived service effectiveness, role suitability, movement, endurance, equipment proficiency, defensive readiness, group reliability, attack, protection, readiness and summary power; recalculated on demand, never stored.
  - Professional wages paid inside the Society season settlement (`soldier_wage` / `soldier_wage_arrears` ledger reasons), unpaid-wage records, arrears settlement, discharge blocked until arrears are settled.
  - Near/distant simulation modes share identity and state; season processing is guarded by `last_processed_season`.
- **Military Equipment System** (`scripts/military/equipment/`):
  - Data-driven `EquipmentDefinition` (9 items: club, spear, sword, bow, wooden shield, gambeson, mail shirt, iron helmet, leather boots), unique `EquipmentInstance` ids, ownership (`government`/`household`/`person`) separate from custody and location.
  - `EquipmentLoadout` + `EquipmentTemplate` (4 templates): preview, confirmation for replacements, missing-slot reporting, individual overrides kept, template edits never overwrite existing loadouts.
  - Government workshop store (wood, stone, iron, leather, cloth), trader material purchases (`material_purchase`), 9 `ProductionRecipe`s, production jobs with real input consumption, workers (speed + quality), deterministic quality from recipe/worker skill/workshop, batch ids, single-output idempotence, waiting-for-materials auto-start, cancel.
  - Durability and wear per season for assigned items, six condition bands, quality vs condition factors; repair orders (materials, citizen fee `equipment_repair`, duration, 85% restore, 1.5 max-durability loss, repair history, single application, cancellation refund).
  - Battlefield recovery registry (`RECOVERABLE → RECOVERED → NEEDS_REPAIR / READY_FOR_STORAGE / SALVAGE_ONLY / UNRECOVERABLE`, ownership policy, no duplicate instances, never left in former loadout/storage), salvage recipes with condition-scaled outputs and retirement guard.
  - Citizen equipment purchase from real market stock (`equipment_purchase`), owner service-use authorization for militia, government equipment returns to the armory on service end/death.
  - `EquipmentManager.invariant_violations()` validator and full JSON `to_dict` / `from_dict` round trip.
- **Data resources:** `resources/equipment/` (9 definitions, `recipes/` 9, `templates/` 4, `salvage/` 9) and `resources/military/` (`service_policy.tres`, `skills/` 7, `roles/` 6, `training/` 6), each folder with a README.
- **Integration:** `PopulationManager` gained `attach_military()` and optional hooks (militia work factor in production, soldier wages in the wage step, season progression, death/departure notifications, professional-soldier civilian job guard); `Market.ITEM_STOCK_DEFAULT` lists equipment stock; `main.gd` creates `MilitaryManager`, advances it with pause/time-scale-aware simulation delta, saves/loads its state and toggles the panel with `M`; `scripts/ui/military_panel.gd` shows roster, candidates, Drill/Discharge/Demobilize, store and produce/buy controls.
- **Tests:** `tests/test_military.gd` (12 test groups, 421 checks).
- **Tooling:** `tools/capture_screenshot.gd` gained a `military` demo mode; captured `screenshots/main_m04_military.png`.

## Verification

- `test_society.gd`: `RESULT checks=315 failures=0`
- `test_family.gd`: `RESULT checks=100 failures=0`
- `test_economy.gd`: `RESULT checks=90 failures=0`
- `test_military.gd`: `RESULT checks=421 failures=0` — includes the exit criterion: recruiting the best woodcutter lowers seasonal wood output (10.0 vs 20.0 in the twin-village check); recovery/salvage duplication guards; JSON save/load round trip with post-load double-apply guards.
- `godot --headless --path . --quit-after 5` runs the main scene without script errors.
- Screenshot: `screenshots/main_m04_military.png` (military panel with a trained, equipped Infantry soldier and a mobilized militia member).

## Docs touched

- None — `docs/` was used read-only.

## Open items / Next steps

- Military Unit System (unit membership, formations, command hierarchy) remains a future system; `unit_id` and `commander_person_id` are reference fields only.
- Equipment/workshop visuals (soldier base, weapon/armor meshes, workshop buildings) belong to the M06 graphics track; `visual_asset` fields are placeholders.
- Market stock for equipment is a flat starting shelf; production is the intended supply route in play.
- Next roadmap milestone: **M05 — World simulation: animals, weather and challenges**.
