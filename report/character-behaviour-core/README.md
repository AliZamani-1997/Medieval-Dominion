# Character Behaviour System — behaviour core

**Date:** 2026-12-30
**Status:** Completed — behaviour core of `docs/rules/Medieval_Dominion_Character_Behaviour_System.md` implemented and tested
**Rule:** `docs/rules/Medieval_Dominion_Character_Behaviour_System.md` §2–§4, §7 (first five), §9; build order row S3 (modes, priorities, schedule, job chains) plus the S5/S6 creative items and the S9 hunter chain data
**Reported as:** `Stage: Character Behaviour System core (S3 row + §7 creative core)`

## Requested

Continue with the new roadmap and take the newly added Character Behaviour System rule into account. A rule skill was created for the document and the behaviour core it defines was implemented on top of the existing simulation without changing the earlier economic rules.

## Done

- **Rule skill** `.workbuddy-ai/skills/medieval-rule-character-behavior-system/SKILL.md` (validated) — distilled principles, modes, priority layers, schedule, job chains, call to arms/combat/training tables, creative systems, §11/§12 formulas, interface/save rules, build order and tests; added to the `medieval-project-skills` index.
- **Behaviour module** (`scripts/behaviour/`):
  - `activity.gd` (`Activity`): winning layer (DANGER, HEALTH, COMMAND, SCHEDULE, FREE), activity state, readable reason, target, clip, chain step, blocked reason, free choice.
  - `job_step.gd` / `job_chain.gd`: data-driven chain resources (`id`, `target`, `clip`, `seconds`, `needs_item`, season flags, `on_blocked`, `fallback_step`, `description`); `steps_for_season()`, `total_seconds()`, `find_step()`.
  - `behaviour_rules.gd`: work share `1 − lost/100`, work windows (20–80, 100–140), free job score `0.40 fit + 0.30 need + 0.15 family + 0.15 ambition` with 0.15 change margin, free-time scoring, energy/spirit/ambition/bell constants.
  - `behaviour_manager.gd`: 0.5 s decision loop with immediate decision on phase change; priority evaluation (danger → health → command/bell → schedule → free); job chain stepping with blocked detection, fallbacks and player reports; energy drain/restore and lost work time; control modes (`set_mode`, `set_mode_for_job`, `set_mode_for_all`, `set_mode_for_group`, `issue_command`, `stand_down`, previous mode restored); danger markers; village bell (alarm/fire/gathering, 30 s window, auto-expiry); `work_share()`; season hooks (spirit drift, ambitions, free job choice, per-day reset); `to_dict`/`from_dict`.
- **Chain data** (`resources/behaviour/chains/*.tres`): farmer (4 seasons + `repair_fences`/`stack_at_edge`), woodcutter (`sharpen_axe`), quarryman (`sort_stone`), builder (wait + report missing materials), guard, hunter (`track_tracks`); every season's scheduled steps total the 100 s work day; fallback steps use `seasons = 0` and are never scheduled.
- **Society integration** (`scripts/society/population_manager.gd`):
  - `attach_behaviour()`, `behaviour.work_share(person)` applied to production next to needs/tool/military/animals factors; `schedule_key()`.
  - `current_season`, `village_chronicle`, `record_chronicle()` (person latest 40 + older count, village latest 200), `award_title()`; chronicle entries for job change, partnership, birth, death, family departure, newcomer arrival, bell, ambition, earned name.
  - Master and apprentice: a youth with a parent in the trade or an adult household member holding the job with higher skill learns at ×2.
  - Earned name `the <Job>` at skill 90; `former_jobs` remembered for family trade and free job choice.
  - Person fields saved and loaded: mode/previous mode/command, activity reason/layer, chain clip/job/step/blocked, energy, spirit, lost work time, free choice, ambition/job/done, titles, former jobs, chronicle + older count.
- **PersonData** (`scripts/society/person_data.gd`): all behaviour fields above; `JobDefinition.workplace_places` for free job choice.
- **Scene and UI**: `main.gd` creates the `BehaviourManager`, attaches it, advances it on simulation time, rings the bell with `B` (alarm), `V` (gathering), `F` (fire), reports blocked workers as toasts, saves/loads behaviour state. `SocietyPanel` shows the activity reason and mode/energy/spirit/ambition/titles in tooltips. `UiIcons`/`DailySchedule` gain STUDYING, WAITING, SHELTERING, FIGHTING; `WorkerVisualManager` keeps a waiting worker at the workplace.
- **Tests**: `tests/test_behaviour.gd` (278 checks) registered in `tests/run_all.gd`.
- **Screenshot:** `screenshots/behaviour_core.png` — main scene with the society panel open after one season; a blocked farmer is reported as a toast ("Dana is blocked at weeding with the hoe (Farmer): missing tool: Hoe").
- **Docs kept current:** `docs/PROGRESS.md` (stage, decisions, open problems). Folder READMEs updated/added for `scripts/behaviour/`, `resources/behaviour/`, `scripts/`, `resources/`, `tests/`, `screenshots/`.

## Verification

- **All 18 suites pass** (`tests/run_all.gd`): **2589 checks, 0 failures** — previous 17 suites unchanged (2311 checks: foundations 47, founders_jobs 90, society 321, family 100, economy 90, military 421, ui 117, visuals 109, animals 70, weather 23, challenges 85, assets 254, services 44, household_depth 109, production 123, needs_housing 148, s9_animals_gate 160) plus behaviour 278.
- **Behaviour checks cover:**
  - Chains: six chains load as data; every chain's seasonal steps total 100 s; clips are character clip names; `on_blocked` values valid; fallback-only steps never scheduled; farmer seasonal step orders match the rule table.
  - Every job chain completes all steps in order in every season with no lost time and no reports; day ends asleep.
  - Blocked chains recover: missing tool → report + `sharpen_axe` fallback, 0 lost; missing seed → report + `repair_fences`, 0 lost; full storage → report + `stack_at_edge`, 0 lost; missing materials → WAITING, report, 100 s lost, work share 0.0, day still completes; tool restored → clean day.
  - Work share: 0 → 1.0, 25 → 0.75, 100/180 → 0.0; 10 s danger → 0.90 share; production drops by exactly the lost share (0.75×) while an unaffected person is unchanged; lost time resets at settlement.
  - Interruptions: danger wins, reason names the danger, chain step saved, resumes the saved step, no further loss; player order (`hold`) wins with a reason; `stand_down` clears the order and restores the mode.
  - Animations off: no clips written, activity state/reason/lost time identical, production/sales/fees/tax/wages/treasury/population identical.
  - Modes: default Assigned; single, job group, selection, whole village; Command remembers the previous mode and Stand down returns to Free (not Assigned); unknown mode refused; priority danger > health > command > schedule.
  - Bell: unknown signal refused; alarm → adults 18–54 with health ≥ 40 arm at the rally point while elders, pregnant, health < 40 and children shelter; answering costs work time; clearing returns to work; gathering → socialising; fire → bucket line; 30 s window and expiry.
  - Free job choice: score formula (0.40/0.30/0.15/0.15), aptitude fit mapping, village need 0 with rich stocks, 0.12 gain below the 0.15 margin keeps the job, family trade (+0.15) and ambition match (+0.15) each lift woodcutter over the margin, wage jobs never self-selected, a player-given wage job is kept, workplace places respected, season-end choice recorded in the chronicle, same seed gives the same choice.
  - Energy/spirit/free time: start rested with spirit from satisfaction; work drains, meals/sleep restore to 100; below 20 energy rests in free time; devout person with a church worships; bright person with a school reads (STUDYING); child studies with a school and plays without; the free choice stays the same for the whole day; spirit drifts 5 toward satisfaction; spirit 0 vs 100 gives identical production.
  - Chronicle/ambitions/names: job, birth and death entries; 40 per person with older count; 200 for the village; one ambition per adult, none for children; craft at skill 80 grants +15 spirit, the name `the Farmer`, ambition/title entries and a summary count; season settlement grants on its own; own house; send a child to school needs a school and a school-age child; skill 90 earns `the Quarryman`; titles never duplicate; apprentice with a master learns twice as fast.
  - Save/load: mode, previous mode, activity reason/layer, chain step/clip/job, energy, spirit, lost time, ambition, titles, chronicle, former jobs, active order, Free mode, danger, RNG state and reports all survive JSON; continuing the day after load gives identical activities, chain steps, energy, lost time, production and treasury.

## Not verified

- The look and feel in a real playthrough (bell hotkeys, toasts, panel tooltips) was only checked through one renderer screenshot; the owner playtest is still welcome.
- Performance impact of the 0.5 s decision loop on the target GTX 950M was not profiled separately (8 founders; the loop is O(persons) per 0.5 s).
- The behaviour layer assumes the day clock runs (`society.set_schedule_time` + `behaviour.advance`); off-screen settlements keep lost time at 0 unless a day ran, so near/far equivalence holds only when no day ran, as before.

## Not implemented yet (rule sections left for later stages)

- §5 call to arms flow, weapons/shields/armour tables, combat formulas, morale, down/wounded/death, orders/stances/squads/formations (S11).
- §6 military training at guard buildings (S11).
- §11 age curve / born–earned split (replaces the elder 70% factor) and §12 growth table — **balance-changing; needs an owner decision** because it changes founder output and the first-year fixture.
- Friendships/rivalries, heirlooms, veterans' tales, memorial, harvest festival, weather habits; character card UI.

## Changed files

- New: `scripts/behaviour/{activity,job_step,job_chain,behaviour_rules,behaviour_manager}.gd`, `scripts/behaviour/README.md`, `resources/behaviour/chains/{farmer,woodcutter,quarryman,builder,guard,hunter}.tres`, `resources/behaviour/README.md`, `tests/test_behaviour.gd`, `.workbuddy-ai/skills/medieval-rule-character-behavior-system/SKILL.md`, `report/character-behaviour-core/README.md`, `screenshots/behaviour_core.png`.
- Modified: `scripts/society/person_data.gd`, `scripts/society/job_definition.gd`, `scripts/society/population_manager.gd`, `scripts/simulation/daily_schedule.gd`, `scripts/simulation/worker_visual_manager.gd`, `scripts/ui/ui_icons.gd`, `scripts/ui/society_panel.gd`, `scripts/main.gd`, `tests/run_all.gd`, `tests/README.md`, `scripts/README.md`, `resources/README.md`, `report/README.md`, `screenshots/README.md`, `.workbuddy-ai/skills/medieval-project-skills/SKILL.md`, `docs/PROGRESS.md` (owner-approved progress file), project memory.

## Decisions I need from the owner

- Whether to adopt §11/§12 (age curve, born/earned split, growth table) now — it replaces the elder 70% factor and lowers early founder output; the first-year fixture would then run with factors forced to 1.0.
- Next stage: S10 industry chains, S11 call to arms/combat/training with this behaviour core, or S5 200-season gate + S4 buyer order first.
