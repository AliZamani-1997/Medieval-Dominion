# Medieval Dominion — Project Memory

## Mandatory standing rule

**Always use the skills inside this project.** Load `medieval-project-skills` (index) and follow every project skill under `.workbuddy-ai/skills/` at the start of every task, regardless of topic.

Project skills:
- `medieval-project-skills` — mandatory entry index; keep it updated when skills change.
- `medieval-blender-assets` — all 3D items authored in Blender; always reuse `tools/blender/` first; category separation; `wanted/<item>.md` for missing Blender-owned items; `docs/architecture/blender_godot_task_split.md` is the ownership reference.
- `medieval-folder-readmes` — every project folder has a concise English `README.md`; update in the same operation as any file/folder change.
- `medieval-naming-conventions` — asset prefixes, hand-off names, Godot/data IDs, doc/tool names; `docs/rules/Medieval_Dominion_Design_Decisions.md` wins conflicts.
- `medieval-docs-and-reports` — `docs/` is read-only reference; explicitly ask the user before any docs change; work reports in `report/<task-name>/`.
- Nine rule skills `medieval-rule-*` — one per file in `docs/rules/`; `medieval-rule-design-decisions` has highest precedence.

## Toolchain

Godot 4.8 (`C:\Godot_v4.8`), Blender 5.3 (`C:\Program Files\Blender Foundation\Blender 5.3`), per root `Config`. GL Compatibility; project root = repo root; `res://tools/medieval_post_import.gd`; curated GLBs in `assets/models/`, materials in `materials/`, `export/` git- and Godot-ignored. Run `godot --headless --path . --import` after a fresh checkout (no `.godot/`).

## Current state

Branch `roadmap/initial`: M00–M08 of own `docs/roadmap/Roadmap.md` complete (commits b4abd49…4fbaa5a; reports in `report/m04-military/` … `report/m08-living-village/`). Owner added `docs/roadmap/New_Roadmap.md` (S0–S14); work now follows it, one stage at a time.

- **S0 audit and baseline done** (report `report/s0-audit/README.md`), awaiting owner approval of the gate. `tests/run_all.gd` runs all 9 suites headless (1329 checks, 0 failures, ~19 s). Baseline `scenes/main.tscn` 1600x900 on GTX 950M: ~18.3–18.8 ms (53–54.5 FPS), 1351–1354 draw calls, ~679k primitives, 92.4 MB static memory (previous R7 350/ANGLE run: ~70 ms).
- S0 findings: no combat/siege/building-health code; no autoloads; no event bus; S2 mostly exists; gaps are S1 material merge (17 of 18 buildings >10 materials), S6 services/literacy drift/goal 50, S7 personal inventory + daily ration, S8 production chains, S10 industry chains, S13 terrain/benchmark scenes, S14 export builds.
- Pending owner decisions: S0 gate approval; permission to create `docs/PROGRESS.md` (New_Roadmap §0.7; `docs/` is read-only without explicit approval).

## Tests

`godot --headless --path . --script res://tests/run_all.gd` → 9 suites, 1329 checks: society 315, family 100, economy 90, military 421, ui 117, visuals 109, animals 69, weather 23, challenges 85.
