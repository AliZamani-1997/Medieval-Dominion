# S6 — Satisfaction, services and first events

**Date:** 2026-12-29
**Status:** Completed — owner moved on to S7 on 2026-12-29 (gate passed; playtest feedback still welcome)
**Roadmap:** `docs/roadmap/New_Roadmap.md` S6 (Society §2, §8–9; Challenge §1–6, phases 1–2)

## Requested

Complete the S6 items that were still open after S0: school, church and healer services; literacy, knowledge and religiousness drift; optional goals at 20 and 50 people (satisfaction modifiers, challenge core/detection/notifications and configurable failure already existed).

## Done

- **Public services** (`scripts/society/population_manager.gd`):
  - `SERVICE_COSTS` (starting balance values, hundredths): school 150.00, church 120.00, healer 100.00; `SERVICE_ORDER = [school, church, healer]`.
  - `open_service(service_id)` — one-time payment from the treasury to the external trader account (materials and labour), ledger reason `service_<id>`; refuses unknown services, already-open services and insufficient treasury; sets `has_school` / `has_church` / `has_healer` (already saved/loaded and already wired into satisfaction and death chance); `service_open()` and `service_cost()` helpers.
- **Learning and drift** (`_update_skills()` → `_update_person_learning()`):
  - Job skill `2 + Intellect/25` per season worked; a youth (14–17) apprenticed to a parent's trade learns **twice** as fast.
  - Knowledge `+1` per season at work.
  - School (open, ages 6–17, and not apprenticed — idle youths attend instead of working): literacy `5 + Intellect/20`, knowledge `+3`.
  - Home literacy `+2` for children under 18 with a literate adult (literacy 50+) in the household.
  - Church (open, age 6+): religiousness drifts `+1` per season.
  - All attributes stay integers 0–100 (gains rounded per season).
- **Optional goals:** `POPULATION_GOALS = [20, 50]` and `population_goal()` (20 until reached, then 50); HUD and society panel population chips show the current goal.
- **UI** (`scripts/ui/society_panel.gd`, `scripts/ui/game_hud.gd`, `scripts/ui/ui_icons.gd`, `assets/ui/icons/`):
  - Services row in the society panel: three icon buttons (school book, church, healer cross) showing the cost, or "Open" (green, disabled) once bought; disabled with a "needs X more coins" tooltip when the treasury cannot pay; tooltips explain each service effect. Player buys through the validated `open_service()` command.
  - Three new SVG icons (`school`, `church`, `healer`), catalog 62 → 65.
- **Screenshot tool:** `capture_screenshot.gd` gained a `society` flag (table jobs, open school, one season, society panel open); screenshot `screenshots/s6_services.png`.
- **Tests:** `tests/test_services.gd` (44 checks) registered in `tests/run_all.gd`.

## Verification

- **All 12 suites pass** (`tests/run_all.gd`): **1674 checks, 0 failures** — foundations 47, society 315, family 100, economy 90, military 421, ui 117, visuals 109, animals 69, weather 23, challenges 85, assets 254, services 44.
- Service purchase: costs and trader payment, ledger reason, refusals (already open, unknown, insufficient treasury), flags through save/load.
- Satisfaction: devout household without church 70 → 67.5 (target 60); with school + healer target 70 → 68.125; with church target 80 → 71.09375; plain household 70 → 72.5 → 74.375.
- Healer: age-65 death chance 11% → 9%.
- Learning: age-8 child without school +2 literacy (home only); with school +9 total literacy (7 school + 2 home) and +3 knowledge; age-3 toddler +2 only; idle youth at school +10 literacy (8 + 2) and +3 knowledge; apprentice (intellect 60) +8.8 skill per season (twice 4.4), +1 knowledge, no school lessons; adult worker +4.0 skill (intellect 50) and +1 knowledge; church drift +1 from age 6, toddler below 6 unchanged.
- Goals: 8 → goal 20; 20 → goal 50; 50 → goal 50.
- Screenshot `screenshots/s6_services.png` inspected: society panel fits the screen, services row shows "Open" for the school and 120.00 / 100.00 for church and healer, goal chip shows 8 / 20.

## Not verified

- **Owner playtest** of the first playable (30 minutes with real decisions, no blockers) — the S6 gate. Balance of the service costs and learning rates is untested by a human.
- Long-run effect of knowledge growth on the economy (the 110-season family run still passes its invariants).

## Docs touched

- `docs/PROGRESS.md` updated (owner-approved file). No other file in `docs/` was changed.

## Open items / Next steps

- Owner: play the S6 first playable and report blockers; decide whether service costs (150 / 120 / 100) and drift rates feel right.
- S7/S8 next per roadmap: personal inventory and representative-day ration, production recipes (planks, firewood, flour, bread, bricks), workshops, house condition, personal needs, near/distant people simulation.
- S5 evidence: extend the family long-run gate to 200 seasons.
