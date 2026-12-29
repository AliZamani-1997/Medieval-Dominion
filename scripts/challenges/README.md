# scripts/challenges

Challenge System (M05): sandbox challenges from world state, context-valid random events, responses, failure configuration and notifications.

## Contents

- `challenge_definition.gd` — `ChallengeDefinition` (`Resource`): category, event kind (`SIMULATION`/`RANDOM`), weight, cooldown, eligibility gates, responses, chain child/severity, auto-resolve duration, failure category/severity.
- `challenge_instance.gd` — `ChallengeInstance` (`RefCounted`): unique instance id, definition, category, severity 1–4 (Minor..Critical), status lifecycle, season timestamps, parent/depth, source, applied responses, outcome.
- `difficulty_profile.gd` — `DifficultyProfile` (`Resource`): independent pressure parameters and random event frequency / escalation / recovery rates.
- `challenge_manager.gd` — `ChallengeManager` (`Node`): definitions loading, simulation detection (food shortage, severe winter, tool shortage, low satisfaction, predator threat), dynamic severity and automatic resolution, random events with eligibility/cooldown/concurrency limits, bounded dependency chains with cycle guard, responses applied once through domain APIs and the treasury ledger, configurable failure categories with grace periods and no-game-over mode, event history, save/load.

## Conventions

- Rules: `docs/rules/Medieval_Dominion_Challenge_System.md` (`medieval-rule-challenge-system` skill). The manager never edits other systems' private data: responses use `Treasury.transfer` and `PopulationManager.challenge_food_relief/challenge_wood_relief` (external trader purchases).
- Season processing is idempotent per season label; one event is never registered twice; resolved challenges do not reactivate without a new occurrence; chains stop at `max_chain_depth` and reject cycles.
