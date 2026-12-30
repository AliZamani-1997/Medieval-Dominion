# S9 — Animals

**Date:** 2026-12-30
**Status:** Completed — Animal System §24 acceptance criteria and §25 invariants pass in `tests/test_s9_animals_gate.gd`
**Roadmap:** `docs/roadmap/New_Roadmap.md` S9 (Animal System §23–26, phases 1–5)

## Requested

Continue with the next stage after S8: S9 — animals (deer, boar, rabbit, wolf, domestication and husbandry, background populations). The core existed from M05; this stage confirms the gate and closes the gaps against Animal System §23 phases 1–5 and §24.

## Done

- **Species resources** (`scripts/animals/animal_species_definition.gd`, `resources/animals/*.tres`):
  - Threat profile per species: `fear_threshold` (deer 0.35, rabbit 0.30, boar 0.45, wolf 0.60, cow 0.40, sheep 0.30, chicken 0.25), `detection_range`, `defend_threshold` (boar 0.5, wolf 0.6, others 1.0), `can_defend` (boar, wolf).
  - Husbandry/work: `feed_per_season` (cow 2.0, sheep 1.0, chicken 0.5), `work_role`/`work_bonus` (cow `plow`, +0.10 farmer output).
  - `states()` / `supports_state()` derive the supported behavior states from category, social structure and flags (deer: no attack/defend; wolf: attack/defend/socialise; domestic: idle/eating/fleeing/injured/dead).
- **Groups — herds and packs** (`scripts/animals/animal_manager.gd`): `groups` (id, species, member_ids, leader_id, state, target); wild social animals join a group of their species up to `group_size` or found a new one; solitary species stay alone; members follow the group target with deterministic offsets; hunting, death, demotion and domestication remove the animal (leader re-elected, empty group removed); save/load stores groups, old saves rebuild them.
- **Behavior state machine**: decisions run on a 1 s simulation interval (`DECISION_INTERVAL`, `decision_updates` counter) with a separate visual rng so movement never perturbs simulation rolls; zero delta (paused time) changes nothing; states: INJURED (low health/condition), SEARCHING_FOOD (hunger ≥ 50), SEEKING_MATE (breeding season, adult, not pregnant), SOCIALIZING (group), WANDERING/IDLE; threat states persist until the season boundary; `animal_state_changed` signal.
- **Threat responses and events**: `respond_to_threat(animal_id, threat_level, context)` picks FLEEING / DEFENDING / ATTACKING / keeps state by the species profile (deer flees above 0.35, boar defends above 0.5, wolf defends at 0.7 and attacks at 0.9, below fear threshold no reaction). Settlement rolls for species that can attack livestock/workers: `kind` "predator", `target_kind` livestock / workers / village, severity minor (≤1 adult) / moderate (2–3) / major (≥4); livestock loses health (12 + 20×aggression + 0–8) and may die; a worker loses `PersonData.health` (4 + 10×aggression + 0–3, `summary["animal_injuries"]`); `resolve_threat()` is idempotent (`resolved` flag), so threat and health systems never apply one outcome twice.
- **Predation pressure**: adult wild carnivores multiply background prey mortality by ×1.15 (`predation_pressure()`), so distant prey declines faster when wolves are active.
- **Hunting and economy**: `hunting_yields()` preview = species `hunt_meat`/`hunt_hide` × condition × age factor (juvenile 0.4, adolescent 0.7, adult/senior 1.0); `hunt()` uses the preview, processes once, moves meat to the household food stock, records meat/hide/household in `hunting_log`, removes the animal from its group and emits `animal_hunted`; wild animals have no owner or custodian; domestic animals refuse hunting.
- **Domestication and husbandry**:
  - `attempt_tame()` eligibility: species must be domesticatable, age ≥ half maturity ("too_young"), health ≥ 40% base and condition ≥ 0.4 ("unhealthy"); habituation builds up to TAMED and persists.
  - `pen_capacity(household_id)` = 8 + 2 per house level above 1; `domestication_refusal_reason()` / `domesticate()` refuse a full pen ("pen_full"); `domestication` keeps the individual id, emits `animal_domesticated` and `animal_owner_changed`.
  - `transfer_ownership(animal_id, new_owner)` moves a domesticated animal to another household as a recorded transfer (`ownership_transfers`, capped 200), clearing a caretaker from the old household; no new animal is created.
  - `assign_caretaker(animal_id, person_id)` sets/clears custody (`custodian_person_id`) for a living adult of the owner household without changing ownership.
  - Feeding: adult domestic animals eat `feed_per_season` food from the owner household (`feed_records`, `summary["animal_feed"]`); fed animals lose 20 hunger, unfed animals gain 15; animals without a household model (standalone tests) graze.
  - Controlled breeding: `set_breeding_allowed(animal_id, bool)` blocks conception by that female or siring by that male.
  - Work: `assign_work(animal_id, role)` / `clear_work()` / `work_bonus(household_id, job_id)` — a fit adult domesticated plow cow adds +10% farmer output; `PopulationManager.attach_animals(manager)` applies the bonus in production; main scene attaches the AnimalManager.
- **Invariants** (`invariant_violations()`, §25): id/key consistency, alive XOR DEAD, dead not pregnant, ranges, supported states, parent order, owner/domestication consistency, owner household exists, work role validity, caretaker in owner household, group membership (one group, species match, wild only, leader is a member), background non-negative, hunting log single processing, simulation level.
- **Save/load**: schema version 1, groups, ownership transfers, feed records, current season, wander rng state; missing fields default cleanly for older saves.
- **UI**: `scripts/ui/animal_panel.gd` (`AnimalPanel`) — species count chips ("Deer 4+15": active + distant), one row per living active animal (health, condition, hunger, behavior state, wild/domestic, taming progress, group, owner, work, caretaker) with Hunt / Tame / Domesticate / Work / Caretaker icon buttons and an inline message; HUD fifth tab `Tab_pack` (hotkey `A`); `main.gd` wires the panel exclusively with the other panels and refreshes it on load; `capture_screenshot.gd` gained the `animals` flag.
- **Tests**: `tests/test_s9_animals_gate.gd` (160 checks) registered in `tests/run_all.gd`; `tests/test_animals.gd` updated for feeding (70 checks).
- **Screenshot:** `screenshots/s9_animals.png` (animal panel after one season: count chips for seven species, deer herd rows with group ids and Hunt buttons, boar and wolf rows).

## Verification

- **All 17 suites pass** (`tests/run_all.gd`): **2311 checks, 0 failures** — foundations 47, founders_jobs 90, society 321, family 100, economy 90, military 421, ui 117, visuals 109, animals 70, weather 23, challenges 85, assets 254, services 44, household_depth 109, production 123, needs_housing 148, s9_animals_gate 160.
- Gate evidence (§24):
  - Identity/attributes: unique ids across spawn/promote/birth; same species differ; sex, age, health, strength, stage, breeding switch and group survive JSON save/load; domestication keeps the id.
  - Reproduction: wrong season, weak female and juvenile refused; eligible pair conceives with sire; one offspring with both parents and a new id; mid-pregnancy save loaded twice gives one birth each; growth bounded by capacity and active cap.
  - Background: changes over seasons within bounds; promotion keeps the total, demotion loses nothing, demotion cannot run twice; active + background = total for every species; promotion stops at `MAX_ACTIVE_WILD`.
  - Behavior/threats: herd group of 4 with leader, fifth founds a new group, solitary boar alone, domestic not grouped; members move toward the group target; hunting the leader re-elects; empty group removed; no decisions before the 1 s interval (1 tick in 1.44 s, ≤11 in 10 s), zero delta changes nothing; hungry → SEARCHING_FOOD, injured → INJURED, adult deer in autumn → SEEKING_MATE; only supported states over 10 s; deer flees at 0.5 and not at 0.2, boar defends at 0.6, wolf attacks at 0.9, defends at 0.7, ignores 0.3; state signal emitted.
  - Threats: livestock threat damage applied once (60 → 29.7), second resolve refused, lethal threat kills once; worker threat injures worker 1 (100 → 85), second resolve no change; 6 threat events over 60 seasons all kind predator with severity and resolved flag; predation pressure ×1.15 with an adult wolf and background deer 25 → 22 with wolf vs 23 without in winter.
  - Hunting: adult 18 meat + 2 hide, half condition 9 meat, juvenile age factor 0.4; meat reaches household stock; hunt recorded once; second hunt refused; wild animal has no owner/custodian; domestic hunt refused with owner kept.
  - Domestication: deer not tameable/domesticatable; calf too_young; sick cow unhealthy; 3 steps to TAMED and persisted; pen 8 at level 1, +2 at level 2, full pen refused then accepted; ownership transfer recorded, same animal count, same owner refused, unknown household refused; caretaker from another household refused, owner's member accepted without changing owner; controlled breeding blocks disabled female/male; feeding 2 food per cow (10 → 8), unfed hunger 15; plow cow +10% farmer output only, unfit cow gives none, wrong role refused; identical villages differ by exactly 10% farm food output with a plow cow attached.
  - Performance: one visual node per active animal only (no node for distant populations); 40 seasons with the starting population take ~65 ms; invariants hold after 40 seasons; save/load preserves totals/groups; old save without groups rebuilds; same seed and inputs give identical animals, groups and background.
  - UI: count chips, one row per active animal, Hunt/Tame/Domesticate/Work/Caretaker buttons with tooltips, actions report through the inline message, HUD `Tab_pack` emits the toggle and highlights.
- Main scene and main menu run headless with no script errors; screenshot inspected.

## Not verified

- Balance of threat chances, damage/injury ranges, feed costs, pen capacity, plow bonus and taming thresholds (starting values; no human playtest).
- Enclosures/buildings, draft equipment, grazing geography and full LOD animal rendering are not built (see Open items).

## Docs touched

- `docs/PROGRESS.md` updated (owner-approved file). No other file in `docs/` was changed.

## Open items / Next steps

- S5 evidence: extend the family long-run gate to 200 seasons; S4 buyer order (other families, then government, then trader).
- S10 industry chains (iron/copper smelting, leather, textiles); S11 gate confirmation (equipment/soldiers already covered by `test_military.gd`); S12 checklist; S13 terrain/benchmarks; S14 tutorial/export.
- Owner playtest of S6–S9 balance.
