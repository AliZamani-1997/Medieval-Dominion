# scripts/behaviour

Character Behaviour System core (docs/rules/Medieval_Dominion_Character_Behaviour_System.md §2–§4, §7, §9).

## Contents

- `activity.gd` — `Activity`: one person's chosen activity for the next decision interval — priority layer (DANGER, HEALTH, COMMAND, SCHEDULE, FREE), activity state, readable reason, target, chain clip/step and blocked reason.
- `job_step.gd` — `JobStep` (`Resource`): one step of a job chain (id, target, clip, seconds, needs_item, season flags, on_blocked, fallback_step, description).
- `job_chain.gd` — `JobChain` (`Resource`): `job_id` + ordered steps; `steps_for_season()`, `total_seconds()`, `find_step()`.
- `behaviour_rules.gd` — `BehaviourRules`: pure formulas — work share, work windows, free job score (0.40 aptitude fit + 0.30 village need + 0.15 family trade + 0.15 ambition match), free-time activity scoring, energy/spirit/ambition constants, bell text.
- `behaviour_manager.gd` — `BehaviourManager` (`Node`): setup loads the chains; `advance(sim_delta, season_seconds)` runs the 0.5 s decision loop (phase changes force an immediate decision), energy and lost work time; priority evaluation; job chain stepping with blocked fallbacks and player reports; control modes (`set_mode`, `set_mode_for_job`, `set_mode_for_all`, `issue_command`, `stand_down`); danger markers; village bell; `work_share()`; season hooks (`on_season_ended`: spirit drift, ambitions, free job choice, per-day reset); `to_dict` / `from_dict`.

## Conventions

- Behaviour never creates goods: `PopulationManager.process_season` multiplies the Society output by `behaviour.work_share(person)`; nothing else in the economy reads behaviour state.
- Visuals never change results: with `animation_enabled = false` only `chain_clip` stops being written; states, reasons, lost time and production stay identical.
- Decisions are deterministic (behaviour has its own seeded RNG, separate from the society RNG, saved in the game save).
- Rule skill: `medieval-rule-character-behavior-system`.
