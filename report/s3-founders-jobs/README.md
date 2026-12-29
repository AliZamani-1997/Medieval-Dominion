# S3 — Founders and jobs gate confirmation

**Date:** 2026-12-29
**Status:** Completed — gate passes in `tests/test_founders_jobs.gd`
**Roadmap:** `docs/roadmap/New_Roadmap.md` S3 (old M01, phases D–E; Society §2, §5, §10)

## Requested

The owner asked what happened to S3 after the work moved S0 → S1 → S2 → S6 → S7. S3 was delivered earlier as part of M01 (society MVP) and M08 (village bodies) and was listed as **exists** in the S0 audit, but its gate had not been confirmed with a dedicated check after S0. This report closes that gap.

## Done

- **Added the S3 gate test** `tests/test_founders_jobs.gd` (90 checks, registered in `tests/run_all.gd`), no production code changes were needed:
  - **Coin accounts instead of a single Gold value:** `treasury`, `trader` and one `house_<id>` account per household exist; there is no `gold` / `village_gold` account and no embedded gold or money field on households; a grant moves exactly the transferred amount, creates no money and is logged with its reason.
  - **Eight founders:** across 30 seeds (240 founders) there are always 8 people in 4 couples (one man, one woman); ages 18–25; born-with attributes 20–80 plus the male +5 strength offset (male strength 25–85, female 20–80; male values above 80 occur, female never); literacy 0–40; knowledge 10–40; religiousness 0–100; all attributes stay 0–100; founders vary between seeds.
  - **Worker bodies linked to `person_id`:** one `WorkerVisual` per founder (`Worker_<id>`, `worker.person_id == person.id`); walking speed `1.7 × (0.8 + Speed / 250)` checked at Speed 0 / 50 / 100 (1.36 / 1.70 / 2.04) and the body's `walk_speed` follows after `sync()`.
  - **`JobDefinition` resources:** five resources (`farmer`, `woodcutter`, `quarryman`, `builder`, `guard`) with the documented base output (30 / 20 / 15 / 0 / 0), product (food / wood / stone), state resource (land / forest / quarry), wage (0 / 0 / 0 / 25 / 25 coins), required tool (hoe / axe / pickaxe / hammer / none) and aptitude weights summing to 1.0; fit stars are five star glyphs for every job.
  - **Assignment panel with star rating:** the society panel lists all eight founders; every person row has a job selector with Idle + the five jobs; selecting a job in the panel assigns it to the person and the row's fit label shows the matching five-star rating.
  - **Gate flow in the running main scene:** the player assigns all eight through the panel's selectors (table plan: woodcutter+farmer, quarryman+farmer, builder+farmer, guard+farmer); every body swaps to the job model and has its work clip (hoe / chop / mine / smith / guard); all eight walk toward work with the walk clip, arrive at their workplaces and show `WORKING` with their job clip during the work phase; after one season the woodcutter has learned job skill; save → change jobs → load restores all eight assignments, the job skill, the season and the eight job bodies.

## Verification

- `godot --headless --path . --script res://tests/run_all.gd`: **14 suites, 1873 checks, 0 failures** (founders_jobs 90 among them; every earlier suite unchanged and green).
- No production code changed for S3; the existing M01/M08/UI implementations satisfy every S3 checklist item and the gate.

## Not verified

- Human playtest feel of the assignment panel (star readability, clicks) — same as the S6/S7 playtest still pending.

## Docs touched

- `docs/PROGRESS.md` updated (owner-approved file). No other file in `docs/` was changed.

## Open items / Next steps

- S4 gate already passes via the first-year fixture in `tests/test_society.gd` (436 coins from the trader, treasury +44.4); its only open checklist item is the Society §6 buyer order (other families, then government, then trader).
- S5 gate test runs 110 seasons; the roadmap asks 200 — still open.
- Next stage after S7/S3: S8 (production recipes, workshops, house condition, personal needs, near/distant simulation).
