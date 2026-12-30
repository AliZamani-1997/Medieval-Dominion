# resources/behaviour

Data-driven behaviour definitions (Character Behaviour System §4).

## Contents

- `chains/` — one `JobChain` `.tres` per job, steps as `JobStep` sub-resources:
  - `farmer.tres` — spring fetch tool → HOE → SOW → return tool; summer HOE weeds → DIG channel; autumn HARVEST → SCYTHE → CARRY to store; winter BUILD repairs → tend animals; fallback `repair_fences` / `stack_at_edge`.
  - `woodcutter.tres` — pick tree → CHOP → SAW → CARRY; fallback `sharpen_axe`.
  - `quarryman.tres` — MINE → CARRY; fallback `sort_stone`.
  - `builder.tres` — collect materials → BUILD (waits and reports missing materials).
  - `guard.tres` — patrol points → GUARD.
  - `hunter.tres` — SNEAK → SHOOT_BOW → SKIN → CARRY; fallback `track_tracks` (data ready for a hunter job).
- Every chain's seasonal steps sum to the 100 s work day. Steps with `seasons = 0` are fallback-only and never scheduled.

## Conventions

- Adding a job behaviour means adding a chain `.tres`, not a new script.
- Clip names match `medieval_character.py`; tool needs use item ids (`tool_axe`, `tool_hoe`, `tool_pickaxe`, `tool_hammer`), other inputs use `seed`, `materials`, `storage`, `arrows`.
