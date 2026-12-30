# S12 — Full challenge system: Challenge System §16 acceptance checklist

**Date:** 2026-12-30
**Status:** Completed — every item of the Challenge System §16 checklist passes; conflicts, region restrictions, per-definition concurrency, difficulty wiring and the dashboard were added
**Roadmap:** `docs/roadmap/New_Roadmap.md` S12 (Challenge System phases 3–7)
**Reported as:** `Stage: S12 — full challenge system (§16 checklist)`

## Requested

Continue with the next open stage: S12 — full challenge system. The M05 core already had definitions, simulation detection, random events, chains, responses, failure configuration and save/load; S12 asked for phases 3–7 and the gate: **the checklist in Challenge §16 passes**.

## Done

- **Challenge data** (`scripts/challenges/challenge_definition.gd`, `resources/challenges/*.tres`):
  - New definition fields: `conflicts` (definitions that cannot be active at the same time), `regions` (allowed regions, empty = any), `affected_systems` (systems/entities shown on the dashboard) and `suggestion` (management advice).
  - All ten definitions filled in: `bandit_raid` ↔ `trader_caravan` conflict, `bountiful_harvest` conflicts with `food_shortage`, every event is village-region, each has its affected systems and a one-line advice text.
- **ChallengeManager** (`scripts/challenges/challenge_manager.gd`):
  - Conflict rules checked in both directions (`_conflict_active`) before a random event or a chain child spawns; `max_concurrent` honoured per definition (`active_count_of`), so a definition can hold up to its configured number of active instances and never more; `current_region` gates events restricted to a region (`_eligible_random`) and is saved/loaded.
  - Difficulty profile wired beyond random frequency: `recovery_rate` scales how long a random event lasts (2.0 halves it, default 1.0 unchanged), `challenge_escalation` lowers the severity a chain needs to trigger (1.5 lets a Moderate food shortage chain; default 1.0 unchanged). The remaining pressure parameters stay independent data hooks for the domain systems.
  - Dashboard helpers: `direction_of(instance)` (WORSENING / IMPROVING / STABLE from the status), `recent_history(limit)`. A response that lowers severity marks the instance `STABILIZING`, one that raises it `ESCALATING`; the spawn copies `affected_systems` onto the instance.
- **Severity naming fix** (`scripts/challenges/challenge_instance.gd`): `severity_name()` now maps 1 → Minor, 2 → Moderate, 3 → Major, 4 → Critical, 5 → Catastrophic (it was off by one, so a Major shortage displayed as "Critical").
- **Dashboard** (`scripts/ui/challenge_panel.gd`, Challenge System §11): each card shows severity, trend (`Trend` label: Worsening / Improving / Stable), duration in seasons (`Duration`), affected systems (`Systems`: "Affects: Society, Market"), origin (simulation / random event / chain with depth), description, management advice (`Advice`) and the response buttons; below the active list a "Recent events" section lists the latest five history entries (started / resolved / response / game over with season, title and severity). The refresh signature covers trend changes and history growth.
- **Gate suite** `tests/test_s12_challenge_checklist.gd` (129 checks) registered in `tests/run_all.gd` — one test per §16 item plus the new rules and the dashboard:
  1. **Sandbox without mandatory missions**: a healthy village settles four seasons with no challenge; no simulation challenge exists outside world-state detection or chains; a raid stays open for two seasons without forcing a response while the village keeps working (population ≥ 8).
  2. **Simulation challenges emerge from world state**: food shortage (empty larders), severe winter (snowstorm), tool shortage (workers without tools), low satisfaction (unhappy households) and predator threat (recorded animal threat) all raised from world state with source `simulation`.
  3. **Random events only when eligible**: bountiful harvest only in summer/autumn and clear/cloudy weather, caravan and raid blocked below their population gate, all blocked outside their region; over 80 seasons every random event that fired respected its season and weather gates.
  4. **Duplicates, conflicts and concurrency**: conflict data and both-direction blocking; while a raid is active the caravan never spawns (16 seasons at 5× frequency); re-processing a season registers nothing; a definition with `max_concurrent` 2 holds at most two active instances and fires again once one fades; a village-restricted event never fires in another region and fires again once the region returns.
  5. **Dynamic severity**: Minor → Major → Minor → resolved as households fall short, stay short, partly recover and recover; statuses ACTIVE → ESCALATING → STABILIZING → RESOLVED; trends STABLE → WORSENING → IMPROVING; a new occurrence is a new instance and the resolved instance stays resolved.
  6. **Chains cannot loop**: a two-definition cycle spawns each definition once; a four-step chain stops at `max_chain_depth`; the real food shortage → economic pressure → social unrest chain stays within the depth limit with at most one active instance per child over a sustained crisis.
  7. **Meaningful responses**: import food pays 30.00 + 8 food/household, lowers severity by two steps and turns the trend to improving; a response applies once; rationing resolves; resolved challenges take no responses; insufficient funds and unknown responses are refused with no side effects; the positive caravan trade delivers 3 food and 2 wood per household.
  8. **Automatic recovery**: a simulation challenge resolves with outcome `automatic` when the condition clears; an unanswered random event fades after its duration; `recovery_rate` 2.0 halves a 4-season event to 2 seasons; `challenge_escalation` 1.5 lets a Moderate food shortage chain while 1.0 does not; difficulty parameters are independent and never change the failure configuration; frequency 0 suppresses every random event.
  9. **Failure categories independent**: with only ECONOMIC enabled a survival crisis does not end the run but an empty treasury does after its grace period; with only SOCIAL enabled treasury/food do not end the run but a collapsing population does; with only MILITARY enabled a critical raid does; the default preset enables survival only.
  10. **Game over disabled**: a sustained economic crisis never ends the run, the pressure keeps counting, the village keeps living, the mode survives save/load, and turning it off lets the configured failure trigger once (signal emitted once).
  11. **Pause and time scaling**: the challenge manager has no per-frame processing; a paused clock (500 s) ends no season and processes no challenge; 179 s at 1x is not a season and 2 more seconds process SPRING once; 44 real seconds at 4x are not a season and one more is; pausing mid-season ends nothing; 1x and 4x clocks processing the same nine seasons produce identical challenge state.
  12. **Save/load without duplicates**: instances, history, cooldowns, failure configuration/pressure, region and the applied response survive a round trip; the saved season is not processed again; a repeated response is refused; three further seasons produce the same active occurrences as the uninterrupted run; a free response still works once after load.
  13. **Performance**: 120 seasons of the full village with the challenge system attached took 182 ms (1.5 ms per season); event history stays ≤ 200, instances bounded (26 total, at most 5 active), the world keeps running with game over disabled.
  - **Dashboard**: one card per active instance with Trend, Duration, Systems and Advice labels, real history rows, and response buttons.
- **Screenshot**: `screenshots/s12_challenge_dashboard.png` — challenge panel after one short season: Food Shortage (Major, Stable, "Affects: Society, Market · simulation", advice, import/ration buttons) and Economic Pressure (Moderate, chain depth 1) plus "Recent events" with both started events.
- **Docs kept current:** `docs/PROGRESS.md`, `scripts/challenges/README.md`, `resources/challenges/README.md`, `scripts/ui/README.md`, `tests/README.md`, `screenshots/README.md`, `report/README.md`, project memory.

## Verification

- **All 23 suites pass** (`tests/run_all.gd`): **3771 checks, 0 failures** — the previous 22 suites (3642 checks) stay green, plus `test_s12_challenge_checklist` 129 checks (the existing `test_challenges` 85 checks stay green with the new rules).
- Main scene runs headless without errors; the dashboard screenshot was captured with the real renderer and inspected.

## Not verified

- No human playtest of the dashboard or the challenge balance (weights, cooldowns, costs, relief amounts, failure grace periods are starting values).
- "Large maps" are not part of the project yet (single village region): performance is measured on a 120-season long run of the full village simulation; region restrictions exist as data (`current_region`) ready for future regions.
- Difficulty pressure parameters (environmental, resource, economic, population, animal, political, military) remain independent data hooks; only random event frequency, challenge escalation and recovery rate are wired into the manager.

## Changed files

- New: `tests/test_s12_challenge_checklist.gd`, `tests/test_s12_challenge_checklist.gd.uid`, `report/s12-challenge-checklist/README.md`, `screenshots/s12_challenge_dashboard.png`.
- Modified: `scripts/challenges/challenge_definition.gd`, `scripts/challenges/challenge_instance.gd`, `scripts/challenges/challenge_manager.gd`, `scripts/ui/challenge_panel.gd`, `resources/challenges/*.tres` (10 definitions), `tests/run_all.gd`, `tests/README.md`, `scripts/challenges/README.md`, `resources/challenges/README.md`, `scripts/ui/README.md`, `screenshots/README.md`, `report/README.md`, `docs/PROGRESS.md` (owner-approved progress file), project memory.

## Decisions taken (recorded in docs/PROGRESS.md)

- Conflict rules are data on both definitions (`bandit_raid` ↔ `trader_caravan`, `bountiful_harvest` → `food_shortage`) and are checked in both directions before a random event or chain child spawns; `max_concurrent` is honoured per definition; events may carry region restrictions (all current events are `village`).
- Difficulty: `recovery_rate` scales random-event duration and `challenge_escalation` lowers the chain severity threshold (both neutral at 1.0); the other pressure parameters stay independent data hooks for the domain systems.
- Severity display: 1 Minor, 2 Moderate, 3 Major, 4 Critical, 5 Catastrophic (fixed an off-by-one in `severity_name()`).
- The dashboard reads only real instances: trend from the status (ESCALATING → Worsening, STABILIZING → Improving, else Stable), duration in seasons, affected systems, origin, advice text from the definition and the last five event-history entries.

## Decisions I need from the owner

- Adopt §11/§12 of the Character Behaviour System (age curve, born/earned split, growth table) now or later?
- Next stage: S13 (terrain, day cycle, benchmark scenes), S14 (tutorial, balance passes, export builds), or the remaining behaviour-rule items.
