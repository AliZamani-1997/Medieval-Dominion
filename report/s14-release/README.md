# S14 — Release quality: guided tutorial, save schema v2, balance simulation, large-village and migration tests, export setup

**Date:** 2026-12-30
**Status:** Mostly done — tutorial, balance simulation, large-village and save-migration tests and the export preset/tool are built and green; the binary export itself (Godot export templates are not installed on this machine), the clean-machine test and human playtests remain open
**Roadmap:** `docs/roadmap/New_Roadmap.md` S14 (Release quality)
**Reported as:** `Stage: S14 — release quality (tutorial, balance simulation, large-village & migration tests, export setup)`

## Requested

The owner asked to review the roadmap from the start, tick what is done and what is not, and continue in order. After S13 the next unfinished stage in order is S14 release quality: menus/settings/tutorial/panels/tooltips, balance passes with headless simulations and playtests, long-run/large-village/save-migration tests, and export builds tested on a clean machine.

Menus, settings, management panels and tooltips already existed (M07, extended through S12); the tutorial is new in this stage.

## Done

### 1. Guided tutorial (`scripts/tutorial/`, `scripts/ui/tutorial_overlay.gd`, `scripts/main.gd`)

- **`TutorialManager`** (`scripts/tutorial/tutorial_manager.gd`, `RefCounted`): four ordered first steps as data — `jobs` (open the Village panel, give every adult founder a job), `end_season` (press N / clock button), `workshop` (open the Workshops panel, run one order), `challenges` (open the Challenges panel). `update(state)` advances through every step whose condition is already met (idle/working adults, `seasons_ended`, `production_runs`, `challenges_opened`), returns whether the step or the finished flag changed; `skip()`, `is_active()`, `current_step()`, `progress_text()` ("1 / 4", "done", "skipped"); `to_dict()` / `from_dict()` for save/load (a saved step beyond the list is clamped and treated as finished). Data only — it never changes simulation state.
- **`TutorialOverlay`** (`scripts/ui/tutorial_overlay.gd`, `PanelContainer`): bottom-left HUD card with the info icon, step title, progress (`1 / 4`), Skip button (`skip_requested` signal), step text and hotkey hint; `setup(tutorial)` + `refresh()`; hides itself when the tutorial is finished or skipped. Anchors bottom-left (`offset_left 66`, `offset_right 446`, `offset_top -160`, `offset_bottom -16`).
- **Main scene wiring** (`scripts/main.gd`): `tutorial` created with the world, overlay added to the HUD layer, `_challenges_opened` set when the challenges panel opens, `_update_tutorial()` feeds the game state each frame and refreshes/hides the card, `_on_tutorial_skip()` handles Skip, the tutorial state is saved under `"tutorial"` and restored on load.

### 2. Save schema v2 and v1 → v2 migration (`scripts/save_manager.gd`)

- `SAVE_VERSION := 2`; `MIGRATIONS = {1: "v1_to_v2"}`; `migrate()` loops through `_migrate_step(from_version, current)` (unknown gap → `{}`).
- `_migrate_v1_to_v2()`: copies the payload, sets version 2, and when the state is a dictionary adds `"tutorial": {"step_index": 0, "finished": true, "skipped": true}` if missing — saves made before the tutorial existed load without showing the first-steps card. A non-dictionary state is kept untouched for the shape check in `load_game`; the input payload is never mutated.
- `tests/test_foundations.gd` updated (48 checks): schema v2, migration map, v1 → v2 payload shape.

### 3. Balance pass with headless simulation (`tools/balance_sim.gd`)

New headless tool that plays the full season loop (society, weather, animals, challenges) with the simple auto-player (table jobs, auto-assign, auto-partner/build house) and prints `TREND` lines every 50 seasons plus a `BALANCE` summary per seed:

```
godot --headless --path . --script res://tools/balance_sim.gd -- [seasons 200] [seeds 11,12,13] [challenges on|off]
```

`challenges off` isolates the society economy (the S5 gate loop); `on` shows how a passive village that never answers crises fares.

**Results, 200 seasons (or until game over), seeds 11 / 12 / 13:**

| Seed | Challenges | Seasons | End pop (peak) | Households (peak) | Births / deaths / arrivals | Closed | Inheritances | Treasury min / end | Trader net | Avg sat / hunger / health | Spoilage / eaten | Game over |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 11 | on | 200 | 117 (167) | 34 (48) | 243 / 187 / 29 | 5 | 2,335.18 | 2.39 / 189.13 | +551.69 | 64.7 / 1.3 / 98.6 | 52,897 / 131,880 | none |
| 11 | off | 200 | 117 (167) | 34 (48) | 243 / 187 / 29 | 5 | 2,335.18 | 2.39 / 189.13 | +551.69 | 64.7 / 1.3 / 98.6 | 52,897 / 131,880 | none |
| 12 | on | 200 | 103 (103) | 32 (32) | 109 / 69 / 30 | 9 | 791.84 | 846.19 / 9,397.02 | +8,626.91 | 60.1 / 3.2 / 99.7 | 14,985 / 48,725 | none |
| 12 | off | 200 | 103 (103) | 32 (32) | 109 / 69 / 30 | 9 | 791.84 | 846.19 / 9,397.02 | +8,626.91 | 60.1 / 3.2 / 99.7 | 14,985 / 48,725 | none |
| 13 | on | 146 | 120 (120) | 42 (42) | 120 / 64 / 28 | 2 | 0.00 | 930.65 / 1,663.07 | +1,164.52 | 63.1 / 2.8 / 99.1 | 16,357 / 49,862 | 37 SUMMER (SURVIVAL) |
| 13 | off | 200 | 161 (170) | 46 (49) | 234 / 163 / 41 | 2 | 4.56 | 6.52 / 110.22 | −557.07 | 62.5 / 2.6 / 98.5 | 44,439 / 118,470 | none |

Run time: 2.2–7.7 s per 200-season seed (seed 11 7.7 s, seed 12 2.2 s, seed 13 7.3 s with challenges off).

**What the pass shows**

- **The society economy is stable over 200 seasons on all three seeds** with the passive auto-player: no invariant failure, no negative account, village coins change only through the trader. Seeds 11 and 13 grow to 167–170 people and 48–49 households (five generations); seed 12 grows slower (103 people) because its RNG gives fewer accepted partnerships/arrivals early on.
- **Challenges are the only failure source:** seed 13 loses at year 37 summer to a SURVIVAL crisis (two consecutive seasons at failure severity) because the auto-player never answers a challenge. The same seed without challenges finishes 200 seasons with 161 alive. This is the intended role of the challenge system, not an economy failure, but it confirms that a passive player can lose a large, otherwise healthy village to an unanswered crisis.
- **Spoilage is the biggest food leak:** 31–40 % of all food produced spoils (seed 11: 52,897 spoiled vs 131,880 eaten; seed 13: 44,439 vs 118,470) because household storage capacity (60 + 30 per house level above 1 + 20 with a chest) fills up faster than the household eats. Candidate tuning knobs: storage capacity, spoilage rate or seasonal harvest spread — an owner decision.
- **The treasury runs thin in the fast-growing seeds:** seed 11 dips to 2.39 coins (around season 150) and seed 13 to 6.52 because the auto-player builds a new house (140 coins) whenever the treasury can afford it. Never negative, but there is no cushion; seed 12, which grows slower, ends with 9,397 coins.
- **Quality of life averages are healthy** across seeds: satisfaction 60–65, hunger 1.3–3.2, health 98.5–99.7. Trader net is positive on two seeds (the village sells more than it buys); seed 13 (challenges off, 161 people) buys more than it sells (−557.07) in its final decades.

### 4. Tests (`tests/test_s14_release.gd`, 75 checks; registered in `tests/run_all.gd`)

- **Tutorial (25 checks):** step order and progress text, every advance condition (idle/working adults, seasons ended, production runs, challenges opened), no-op once finished, one-update completion when every condition is met, skip behaviour, JSON save round trip at the workshop step, clamping of an out-of-range saved step (20); overlay card content, Skip button signal, hiding after skip (5).
- **Save migration (12 checks):** v1 → v2 payload (version, state kept, tutorial finished+skipped), input not mutated, existing tutorial kept, v2 pass-through, future version rejected, broken state kept; real file round trip — a v1 save file written to `user://saves/savegame.json` loads with its state intact and no first-steps card, a v2 file round-trips the tutorial step (the player's existing save file is backed up and restored).
- **Large village (22 checks):** 4 founder households + 60 borough households (two parents, two children each) = **248 people / 64 households**, every adult employed (128 adults, 0 idle); 12 full seasons with weather, animals and challenges (no-game-over) and invariants each year: coin conservation every season, no negative household/treasury account, stocks non-negative, satisfaction 0–100, every resident in an active household; population 282 after 12 seasons (never below 200), 31 births; **average season 76–79 ms, slowest 94–103 ms**; save/load round trip keeps the full state and the reloaded copy plays the next season with identical summaries.
- **Export setup (16 checks):** `export_presets.cfg` parses, preset 0 is "Windows Desktop" exporting to `export/windows/MedievalDominion.exe`, `embed_pck` true, x86_64, `tests/*`, `tools/*`, `report/*`, `docs/*` excluded from the build, `export/.gdignore` present; `tools/export_game.gd` and `tools/balance_sim.gd` parse and instantiate; the export tool reads the Windows preset from the config, reports unknown presets as missing, expects `windows_release_x86_64.exe` and looks up templates for the running Godot version.
- **All suites:** 25 suites, **3,920 checks, 0 failures** (`tests/run_all.gd`).

### 5. Export setup (`export_presets.cfg`, `tools/export_game.gd`, `.gitignore`)

- **`export_presets.cfg`** (now tracked; the `/export_presets.cfg` ignore line was removed from `.gitignore`): preset 0 "Windows Desktop" → `export/windows/MedievalDominion.exe`, `embed_pck=true`, `x86_64`, `export_filter="all_resources"`, `exclude_filter="tests/*, tools/*, report/*, docs/*, screenshots/*, godot_tools/*, export_presets.cfg"`.
- **`tools/export_game.gd`**: `godot --headless --path . --script res://tools/export_game.gd -- [--dry-run] [--preset "Windows Desktop"] [--out path]`. Validates the preset and the matching export templates, then runs `--export-release` and reports the output size. Exit codes: 0 exported / dry run ok, 1 export failed, 2 export templates missing, 3 preset missing. Static helpers `preset_info()`, `template_version()`, `templates_directory()`, `template_name()`.
- Verified on this machine: `--dry-run` prints `EXPORT preset=Windows Desktop platform=Windows Desktop path=H:/Game/Medieval-Dominion/export/windows/MedievalDominion.exe templates=missing (C:/Users/aliza/AppData/Roaming/Godot/export_templates/4.8.stable)` and exits 0; a real run exits 2 with the install hint. **The export templates directory is empty on this machine**, so no binary was built.
- `export/` stays build output (`/export/*` ignored, `export/.gdignore` tracked).

### 6. Screenshot and docs

- **Screenshot:** `screenshots/s14_tutorial.png` — main scene at start with the tutorial card bottom-left: "Put your founders to work · 1 / 4 · Skip", the step text and "→ Village panel (C)".
- **Docs kept current:** `docs/PROGRESS.md`, `scripts/README.md`, `scripts/ui/README.md`, `scripts/tutorial/README.md`, `tools/README.md`, `tests/README.md`, `screenshots/README.md`, `report/README.md`, project memory.

## Not verified / still open

- **Binary export and clean-machine test:** the Godot 4.8 export templates are not installed (`%APPDATA%/Godot/export_templates/4.8.stable` is empty). Install them (Editor > Manage Export Templates) and run `godot --headless --path . --script res://tools/export_game.gd`; the exported `export/windows/MedievalDominion.exe` then needs a run on a clean Windows machine (no Godot installed) — owner action.
- **Human playtests** of the tutorial card, the balance numbers above and the S6–S12 tuning values are still not recorded; the balance pass is a headless simulation with a passive auto-player, not a human playtest.
- The auto-player never answers challenges, so the `challenges on` run is a lower bound of what a player can achieve.
- Balance observations (spoilage share, thin treasury, passive-crisis loss) are recorded as notes; no tuning values were changed in this stage.

## Changed files

- New: `scripts/tutorial/tutorial_manager.gd`, `scripts/tutorial/README.md`, `scripts/ui/tutorial_overlay.gd` (+ `.uid`), `tools/balance_sim.gd` (+ `.uid`), `tools/export_game.gd` (+ `.uid`), `tests/test_s14_release.gd` (+ `.uid`), `export_presets.cfg`, `report/s14-release/README.md`, `screenshots/s14_tutorial.png`.
- Modified: `scripts/main.gd`, `scripts/save_manager.gd`, `tests/test_foundations.gd`, `tests/run_all.gd`, `.gitignore`, `docs/PROGRESS.md` (owner-approved progress file), `scripts/README.md`, `scripts/ui/README.md`, `tools/README.md`, `tests/README.md`, `screenshots/README.md`, `report/README.md`, project memory.

## Decisions taken (recorded in docs/PROGRESS.md)

- The tutorial is four data-driven first steps (jobs → end season → workshop order → challenges panel) that only read game state; a save from before the tutorial (schema v1) loads with the tutorial marked finished and skipped so returning players do not see the first-steps card; schema v2 adds `"tutorial"`.
- `export_presets.cfg` is tracked from now on (the ignore line was removed) so the Windows build is reproducible; the export preset excludes tests, tools, reports, docs, screenshots and godot_tools from the shipped build.
- The balance simulation is a tool (`tools/balance_sim.gd`), not a test: it prints trend and summary lines for review and is not part of `run_all.gd`; the large-village invariants are asserted in `tests/test_s14_release.gd` with a 2,000 ms worst-season / 500 ms average budget.
- No balance values were changed: the observed spoilage share, thin treasury and passive-crisis loss are reported for the owner's decision.

## Decisions needed from the owner

- Install the Godot 4.8 export templates (or point `custom_template/release` at a local template) so the Windows build can be produced and tested on a clean machine.
- Balance tuning: lower spoilage (higher storage capacity, lower 10 % rate or smaller harvest spikes), give the auto-player/player a treasury cushion, or keep as is?
- Should the tutorial also cover the day clock / pause-speed hotkeys, or stay at four steps?
- Whether to tick the S14 checkboxes inside `docs/roadmap/New_Roadmap.md` itself (docs are read-only; the ticked copy is in `docs/PROGRESS.md` and `report/roadmap-audit/README.md`).
