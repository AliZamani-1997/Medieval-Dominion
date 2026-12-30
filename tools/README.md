# tools

Project tooling: Blender asset generators and the Godot post-import script.

## Contents

- `medieval_post_import.gd` — Godot `EditorScenePostImport` script (`res://tools/medieval_post_import.gd`); rebuilds bump detail with triplanar noise and shares materials in `res://materials/`. Local source copy lives in `godot_tools/medieval_post_import.gd`.
- `capture_screenshot.gd` — screenshot helper for visual QA (`godot --path . --rendering-driver opengl3 --script res://tools/capture_screenshot.gd -- <scene> <out.png> [target_x target_z view_size] [demo] [society] [workshop] [military] [troops] [pause] [settings] [clear] [rain] [snow] [fog] [challenges] [evening] [animals] [toarms] [industry] [trade]`; `toarms` adds armoury gear, enrols one trainee, rings the alarm bell (call to arms), starts a wolf encounter and opens the military panel; `industry` smelts iron, tans leather, weaves cloth, forges an axe, starts a second iron run, advances 5 s and opens the workshop panel scrolled to the industry rows; `trade` assigns the table jobs with their tools, makes one household short of food, ends two seasons, shows the family-purchase toast and opens the society panel; `demo` assigns the table jobs and ends one year; `society` assigns the table jobs, opens the school, ends one season and opens the society panel; `workshop` buys inputs, starts planks and bricks orders, advances 15 s and opens the workshop panel; `evening` assigns jobs, opens the church, ends a season and sets the clock to 150 s (shopping, worship, chores); `animals` ends a season and opens the animal panel; `military` recruits/trains/equips a soldier, mobilizes a militia member and opens the society + military panels; `troops` does the same recruitment without panels; `pause` opens the pause menu and `settings` the settings card; `clear`/`rain`/`snow`/`fog` force weather visuals; `challenges` shortens households, ends a season and opens the challenges panel).
- `benchmark.gd` — M06 frame-time benchmark (`godot --path . --rendering-driver opengl3 --resolution 1600x900 --script res://tools/benchmark.gd -- [quality 0..3] [frames 180]`): loads the main scene with a quality preset and prints average/min/max frame time, FPS, draw calls, primitives and static memory.
- `benchmark_buildings.gd` — S1 profile (`godot --path . --rendering-driver opengl3 --resolution 1600x900 --script res://tools/benchmark_buildings.gd -- [view_size 75] [frames 120]`): spawns 30 building instances (all 18 curated models plus repeats) on a 6x5 grid and prints the same frame-time, draw-call, primitive and memory line.
- `blender/` — Blender Python generators for every 3D item and batch GLB export. See [blender/README.md](blender/README.md).

## Conventions

- `tools/blender/` is the single source for 3D assets; reuse existing generators before adding new ones (`medieval-blender-assets` skill).
