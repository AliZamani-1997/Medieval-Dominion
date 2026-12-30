# scripts/challenges

Challenge System (M05): sandbox challenges from world state, context-valid random events, responses, failure configuration and notifications.

## Contents

- `challenge_definition.gd` — `ChallengeDefinition` (`Resource`): category, event kind (`SIMULATION`/`RANDOM`), positive flag, weight, cooldown, `max_concurrent`, eligibility gates (population, seasons, weather, treasury, `regions`), `conflicts` (definitions that cannot be active together), `affected_systems`, `suggestion` (dashboard advice), responses, chain child/severity, auto-resolve duration, failure category/severity.
- `challenge_instance.gd` — `ChallengeInstance` (`RefCounted`): unique instance id, definition, category, severity 1–4 (Minor..Critical via `severity_name()`), status lifecycle, season timestamps, parent/depth, source, region, affected systems, applied responses, outcome.
- `difficulty_profile.gd` — `DifficultyProfile` (`Resource`): independent pressure parameters and random event frequency / escalation / recovery rates.
- `challenge_manager.gd` — `ChallengeManager` (`Node`): definitions loading, simulation detection (food shortage, severe winter, tool shortage, low satisfaction, predator threat), dynamic severity and automatic resolution, random events with eligibility/cooldown/`max_concurrent`/conflict (`_conflict_active`) and region (`current_region`) limits, bounded dependency chains with cycle guard (escalation lowers the chain threshold), responses applied once through domain APIs and the treasury ledger (status turns STABILIZING/ESCALATING with the severity delta), configurable failure categories with grace periods and no-game-over mode, difficulty profile (random frequency, recovery rate on event duration, challenge escalation), event history and dashboard helpers (`direction_of`, `recent_history`), idempotent save/load (instances, history, cooldowns, failure state, difficulty, region, RNG).

## Conventions

- Rules: `docs/rules/Medieval_Dominion_Challenge_System.md` (`medieval-rule-challenge-system` skill). The manager never edits other systems' private data: responses use `Treasury.transfer` and `PopulationManager.challenge_food_relief/challenge_wood_relief` (external trader purchases).
- Season processing is idempotent per season label; one event is never registered twice; resolved challenges do not reactivate without a new occurrence; chains stop at `max_chain_depth` and reject cycles; conflicting definitions never run together and a definition never exceeds its `max_concurrent`; there is no per-frame processing (challenges only react to season settlement).
