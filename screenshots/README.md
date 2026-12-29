# screenshots

Visual QA captures of the M00 scenes (Godot GL Compatibility renderer, 1600x900).

## Contents

- `test_stage_overview.png` — full test stage gallery: 9 buildings (House / Sawmill / Stonecutter L1–L3) and 7x5 crop plant grid.
- `test_stage_plants.png` — closer view of the crop plant grid.
- `test_stage_plants_closeup.png` — tight close-up of several crop plants.
- `main_village_overview.png` — the main foundation scene at default camera (houses, sawmill, stonecutter, MultiMesh crop plots).
- `main_m01_society.png` — main scene with the M01 society panel (jobs assigned, one season ended: treasury 1012.23 coins).
- `main_m02_family.png` — main scene with the M02 panel after one year (household resident counts, stocks, mood, ages).
- `main_m03_economy.png` — main scene with the M03 panel: living standard per household, daily activity per person (WORKING at 50 s), purchases summary.
- `main_m04_military.png` — main scene with the M04 military panel: one trained/equipped professional soldier (Infantry, READY), one mobilized militia member, citizen candidates and workshop produce/buy controls.

## Regenerate

```
godot --path . --rendering-driver opengl3 --resolution 1600x900 \
  --script res://tools/capture_screenshot.gd -- res://scenes/test_stage.tscn res://screenshots/test_stage_overview.png
```

Optional trailing arguments `target_x target_z view_size` move the isometric camera for a close-up. Add `demo` to assign the first-year table jobs, end one year and set the clock to 50 s (morning work) before capturing; add `military` for the M04 military panel demo.
`.gdignore` keeps this folder out of Godot's asset import.
