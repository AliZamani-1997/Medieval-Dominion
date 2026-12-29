# scripts/core

Cross-system infrastructure (S2): the central event bus.

## Contents

- `event_bus.gd` — `EventBus` (`RefCounted`, shared instance via `EventBus.shared()`): signals `season_processed`, `money_transferred`, `challenge_started`, `challenge_resolved`, `game_over`. Systems emit after their own state changes; `EventBus.reset()` drops listeners for tests.

## Conventions

- No autoload: the shared instance lives on the class so headless tests work without the scene tree.
- Systems keep their own local signals; the bus is for cross-system listeners.
