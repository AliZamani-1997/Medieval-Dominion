# S2 — Foundations gate confirmation

**Date:** 2026-12-29
**Status:** Completed — gate checks pass; two policy decisions recorded for the owner
**Roadmap:** `docs/roadmap/New_Roadmap.md` S2 (parallel track confirmed after the S1 gate)

## Requested

Confirm the S2 gate after S1: simulation clock, stable IDs, seeded RNG, event bus, ledger/accounts, inventory with ownership and transfer, finite market stock, versioned save/load; tests must show that internal trade creates no money or goods, no account goes negative without credit, and save → load → save gives identical data.

## Done

- **Central event bus** (`scripts/core/event_bus.gd`, new folder `scripts/core/` with README): `EventBus` (`RefCounted`) with one shared instance (`EventBus.shared()`, `EventBus.reset()`), no autoload needed, so headless tests work without the scene tree. Signals: `season_processed`, `money_transferred`, `challenge_started`, `challenge_resolved`, `game_over`.
  - Wired emitters: `Treasury.transfer` (`money_transferred`), `PopulationManager.process_season` (`season_processed`), `ChallengeManager` (`challenge_started`, `challenge_resolved`, `game_over`). Existing per-manager signals stay as they are; nothing was renamed or restructured.
- **Save migration hook** (`scripts/save_manager.gd`): `migrate(payload)` upgrades older payloads step by step through `MIGRATIONS` (empty until the first format change) and rejects version 0, missing version and newer versions; `load_game()` now goes through it. Schema stays at version 1.
- **S2 gate test** (`tests/test_foundations.gd`, 47 checks; added to `tests/run_all.gd`):
  - Clock: 180 s season, half-season advance, pause stops the clock, 2×/4× speed, `skip_season`, year rollover, signals.
  - IDs and RNG: unique person ids, counters above every issued id, counters restored by load and never reused, same seed + same inputs → identical society data, different seed → different data.
  - Ledger: internal transfer creates no money, every transfer logged with reason and positive amount, household/treasury overdraft refused without changing balances, trader payment raises village coins by exactly the amount, and **village coins + trader account stay constant across 8 simulated seasons** with no village account negative.
  - EventBus: money, season, challenge started/resolved events fire; `reset()` drops listeners.
  - Save versioning: current version passes, newer/0/missing versions are rejected.
  - Save → load → save: the full state (`society`, `military`, `weather`, `animals`, `challenges`, clock) is saved in the `main.gd::_save()` shape, JSON round-tripped, migrated, loaded into fresh managers the `main.gd::_load()` way and saved again: structurally identical. A second save/load cycle is byte-identical, and the next simulated season matches the original.

## Verification

- `godot --headless --path . --script res://tests/run_all.gd`: **12 suites, 1674 checks, 0 failures** (foundations 47, society 315, family 100, economy 90, military 421, ui 117, visuals 109, animals 69, weather 23, challenges 85, assets 254, services 44).
- Main scene headless: exits 0 with no errors.

## Notes for the owner

- **Save fidelity detail:** JSON has one number type, so free-form history records (`military` history payloads, `animals.season_products`, `challenges.event_history`) come back with ints as floats (e.g. `3500` → `3500.0`) and `StringName` ids as strings on the first load; values are numerically equal and typed fields are restored as ints/StringNames. The gate test compares structurally (key order ignored, int/float by value, strings by text) and proves the second cycle is byte-identical. If byte-identical first-cycle saves are required, the three history serializers can cast their payloads later.
- **Decisions taken (reported, not blocking):** event bus implemented as a shared-instance `RefCounted` (no autoload, keeps tests simple); save schema stays at version 1 with the migration hook in place.
- Inventory ownership/custody, finite market stock, accounts and the versioned save already existed from M01–M05 and are covered by the existing suites.

## Docs touched

- `docs/PROGRESS.md` updated (owner-approved file). No other file in `docs/` was changed.

## Open items / Next steps

- S3–S5 already exist from M01–M03; the only open S5 evidence gap is the 110-season gate run (roadmap asks 200).
- S6 services/learning/goals completed in `report/s6-services/README.md`; the first-playable owner playtest is the remaining S6 gate item.
