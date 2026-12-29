# scripts/ui

Runtime UI built in code (no .tscn needed).

## Contents

- `society_panel.gd` — `SocietyPanel`: treasury and population summary, per-household stock/mood lines, and a per-person job selector with fit stars (★) for the selected job.
- `military_panel.gd` — `MilitaryPanel` (M04): soldier roster (rank, role, readiness, morale, power, equipment count, wage), citizen candidates with Recruit/Militia buttons, soldier Drill/Discharge/Demobilize actions, government workshop store and produce/buy-material buttons. Submits validated manager commands only.
