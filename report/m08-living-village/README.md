# M08 — Living village: villager and soldier visuals

**Date:** 2026-12-29
**Status:** Completed

## Requested

The user noticed there was nobody visible in the 3D village and asked whether that was intentional; after the explanation (people existed only as Society data; character visuals had been deferred to the graphics track) the user approved implementing the visual layer now, covering **villagers + soldiers**, and recording it as **M08** in the roadmap (explicit approval given via question).

## Done

- **Roadmap (approved docs change):** `docs/roadmap/Roadmap.md` — added `### M08 — Living village: villager and soldier visuals` (Build + Exit) and the matching summary row; earlier milestones untouched.
- **Blender export (reused existing generator):**
  - `tools/blender/medieval_character.py` — `build(..., clips=None)` extension so a chosen subset of clips can be baked per model.
  - `tools/blender/medieval_character_export.py` — batch export of 10 `CHR_*` GLBs (reuses `medieval_character.py` presets), decimating each character from ~200k+ triangles to 18.8k–23.2k triangles (11–15 materials, 596–773 KB each), with `idle`/`walk` plus the job work clip or `guard`/`thrust`.
- **Curated models:** `assets/models/CHR_Civilian_Male_A.glb`, `CHR_Civilian_Female_A.glb`, `CHR_Civilian_Child_A.glb`, `CHR_Civilian_Farmer_A.glb` (hoe), `CHR_Civilian_Woodcutter_A.glb` (chop), `CHR_Civilian_Quarryman_A.glb` (mine), `CHR_Civilian_Builder_A.glb` (smith), `CHR_Civilian_Guard_A.glb` (guard), `CHR_Soldier_Infantry_Base.glb` (guard, thrust), `CHR_Militia_Spear_Base.glb` (guard); imported through the existing post-import script with shared materials.
- **Runtime visual layer:** `scripts/simulation/worker_visual.gd` (`WorkerVisual`: model instance, `AnimationPlayer`, walk/work/idle clips, movement, smooth turning, hides at home while asleep) and `scripts/simulation/worker_visual_manager.gd` (`WorkerVisualManager`: one body per living person; model chosen by service status → child age → job → sex; household→house-door and job→workplace layout; daily routine targets; on-duty soldiers/militia posted at the guard post; sync on `state_changed`; `reset()` for save/load).
- **Main scene wiring:** `scripts/main.gd` creates `WorkerVisualManager` after `MilitaryManager`, advances it each frame with the schedule clock and resets it on load; `tools/capture_screenshot.gd` gained a `troops` flag and pre-walks villagers to their current destinations for captures.
- **Tests:** `tests/test_visuals.gd` (5 groups, 109 checks): model files/clips/meshes, spawn and model selection (sex, jobs, service, child, death), daily-routine movement and animations, walking-speed formula, guard-post spacing, leave behaviour, layout positions, reset, save/load rebuild, and main-scene integration with live model swaps.
- **Screenshots:** `screenshots/main_m08_village.png` (morning work: farmers in fields, builder and guard near the centre) and `screenshots/main_m08_soldiers.png` (close-up of soldier, militia, guard and builder at the guard post).

## Verification

- `test_society.gd`: `RESULT checks=315 failures=0`
- `test_family.gd`: `RESULT checks=100 failures=0`
- `test_economy.gd`: `RESULT checks=90 failures=0`
- `test_military.gd`: `RESULT checks=421 failures=0`
- `test_ui.gd`: `RESULT checks=113 failures=0`
- `test_visuals.gd`: `RESULT checks=109 failures=0`
- `godot --headless --path . res://scenes/main.tscn --quit-after 10` runs cleanly with workers present.
- Real-renderer captures (`opengl3`, 1600x900) inspected: villagers visible at fields and guard post with correct scale and work poses.

## Docs touched

- `docs/roadmap/Roadmap.md` — added M08 section and summary row. Explicit user approval was given in this session (question: build the visual layer now and record M08; user selected "بله + ثبت M08 در نقشه راه (پیشنهادی)" and scope "روستاییان + سربازان").

## Open items / Next steps

- Villagers walk in straight lines without a navigation mesh; they can pass through fences/plots on long walks (M06 graphics/navigation work can add waypoints).
- No per-person look variation yet (one male/female/child model each; hair/skin variation would need more exported variants or shader work).
- Next roadmap milestones: M05 world simulation (animals, weather, challenges), M06 graphics/performance (character LOD, animation-distance updates, combat poses).
