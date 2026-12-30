# screenshots

Visual QA captures (Godot GL Compatibility renderer, 1600x900).

## Contents

- `test_stage_overview.png` — full test stage gallery: 9 buildings (House / Sawmill / Stonecutter L1–L3) and 7x5 crop plant grid.
- `test_stage_plants.png` — closer view of the crop plant grid.
- `test_stage_plants_closeup.png` — tight close-up of several crop plants.
- `main_village_overview.png` — the main foundation scene at default camera (houses, sawmill, stonecutter, MultiMesh crop plots).
- `main_m01_society.png` — main scene with the M01 society panel (jobs assigned, one season ended: treasury 1012.23 coins).
- `main_m02_family.png` — main scene with the M02 panel after one year (household resident counts, stocks, mood, ages).
- `main_m03_economy.png` — main scene with the M03 panel: living standard per household, daily activity per person (WORKING at 50 s), purchases summary.
- `main_m04_military.png` — main scene with the M04 military panel: one trained/equipped professional soldier (Infantry, READY), one mobilized militia member, citizen candidates and workshop produce/buy controls.
- `main_m07_menu.png` — M07 main menu: crest, title, New Game, Continue, Settings and Quit buttons with icons.
- `main_m07_hud.png` — M07 in-game HUD: top bar (season, year, progress, coins/population/soldiers chips, time controls), side tabs, icon-driven society and military panels, bottom toast.
- `main_m07_pause.png` — M07 pause menu overlay on `Esc`: Resume, Save Game, Load Game, Settings, Main Menu, Quit to Desktop.
- `main_m08_village.png` — M08 living village at morning work time: farmers with hoes in the crop fields, builder with hammer and guard with spear near the village centre, HUD bar and toast.
- `main_m08_soldiers.png` — M08 close-up of the guard post: chainmail soldier with spear and shield, militia spearman, civilian guard and the builder.
- `main_m06_village.png` — M06 settlement overview: houses, church, school, healer, market, smithy, builder yard, guard keep, mill, bakery, roads, forest ring, rocks, villagers and animals in clear summer weather.
- `main_m06_weather.png` — M06 snowstorm: snow cover over the ground, denser depth fog, weather chip showing Snowstorm.
- `main_m06_challenges.png` — M05 challenges panel: Food Shortage (Major), Tool Shortage (Moderate) and Trader Caravan (Moderate) with response buttons, weather chip and toast.
- `s1_village.png` — S1 village overview after the material merge (10 or fewer materials per building), clear summer weather.
- `s1_house_l2.png` — S1 close-up of `BLD_House_L2` (plaster, timber frame, stone base, roof, shutters, bump detail).
- `s1_town.png` — S1 town view: church (slate roof), guard keep, market, smithy, bakery and houses.
- `s1_lod_far.png` — S1 far view (view size 90) where distant buildings swap to their `_LOD1` proxies.
- `s1_test_stage.png` — S1 test stage gallery: House / Sawmill / Stonecutter L1–L3 and the 7x5 crop plant grid.
- `s6_services.png` — S6 society panel: services row (school open, church and healer costs), households, jobs and the population goal chip.
- `s7_day.png` — S7 main scene after one simulated year with the representative-day ration cycle: Spring Year 2, HUD chips and the season-end toast.
- `s8_workshops.png` — S8 workshop panel: store chips, five recipe rows (planks 75%, bricks 50%, others idle) with Buy / Start / Sell buttons and the fourth HUD tab.
- `s8_society_needs.png` — S8 society panel after a season: household rows with the condition-tinted house icon and living standard, person rows with the personal satisfaction mood stat (93/85).
- `s8_evening_routine.png` — S8 evening routine at 150 s with the church open: villagers at the market, at the church and around the village.
- `s9_animals.png` — S9 animal panel after one season: species count chips (active + distant), deer herd rows with group ids and Hunt buttons, boar and wolf rows.
- `behaviour_core.png` — Character Behaviour System core: society panel at morning work time with jobs assigned, and a blocked-worker toast ("Dana is blocked at weeding with the hoe (Farmer): missing tool: Hoe").
- `s11_to_arms.png` — S11 call to arms: military panel with To arms / Stand down buttons and the training chip (1/2), eight militia rows after the alarm bell, and the toast "To arms! 8 answered the call, 0 defending home."
- `s10_industry.png` — S10 industry chains: workshop panel scrolled to the industry rows — smelter busy on copper while iron runs at 17 %, leather 2 and cloth 1 in the store with Sell/Deliver buttons, Forge Axe at 20 %, and the 24 store chips with the full-colour item icon of every good (ores, coal, hide, wool, flax, metals, textiles, tools); the copper row also offers Deliver.
- `s13_terrain_region.png` — S13 world: main scene at view 64 — the village on its flat plateau, hills with region trees and rocks, the region road running east through the hills, the pond and the lake at the edge, warm dawn light from the day cycle.
- `s12_challenge_dashboard.png` — S12 challenge dashboard after one short season: Food Shortage (Major, Stable, "Affects: Society, Market · simulation", advice, import/ration buttons) and Economic Pressure (Moderate, chain depth 1), with the Recent events list showing both started events.
- `s4_buyer_order.png` — S4 buyer order: society panel and HUD after two seasons with one short household — toast "Neighbours first: 15 food bought from another family, 37 left for the trader", household rows with owner icons (coin, food, wood, stone, house/hearth with a coloured condition dot, job tools) and monochrome placeholders for the pending UI chrome icons.
- `s14_tutorial.png` — S14 tutorial: main scene at start with the first-steps card bottom-left — "Put your founders to work · 1 / 4 · Skip", the step text ("Open the Village panel (C) and give every adult founder a job. Fit stars show who suits each job best.") and the hint "→ Village panel (C)".

## Regenerate

```
godot --path . --rendering-driver opengl3 --resolution 1600x900 \
  --script res://tools/capture_screenshot.gd -- res://scenes/test_stage.tscn res://screenshots/test_stage_overview.png
```

Optional trailing arguments `target_x target_z view_size` move the isometric camera for a close-up. Flags: `demo` (table jobs, one year, 50 s morning work), `military` (recruit/train/equip + open society and military panels), `troops` (same recruitment without panels), `pause`, `settings`, `clear` (clear summer weather), `rain`, `snow`, `fog`, `challenges` (short households, end a season and open the challenges panel), `society` (open the school, end a season and open the society panel), `workshop` (open the workshop panel), `evening` (jobs, open church, one season, 150 s evening routine), `animals` (one season, open the animal panel), `toarms` (armoury gear, one training enrolment, alarm bell call to arms, wolf encounter, military panel open), `industry` (smelt iron, tan leather, weave cloth, forge an axe, second iron run, 5 s into the orders, workshop panel scrolled to the industry rows), `trade` (table jobs with tools, one short household, two seasons, family-purchase toast and the society panel).
`.gdignore` keeps this folder out of Godot's asset import.
