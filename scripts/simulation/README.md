# scripts/simulation

Visual daily routine, weather state and the living-village body layer (Closed Living Economy §17, M05, M08).

## Contents

- `daily_schedule.gd` — `DailySchedule`: daily routine inside a 180 s season (breakfast 20 s, travel + morning work 60 s, meal 20 s, work 40 s, home 20 s, sleep 20 s) and the §5.2 activity states (`EATING`, `TRAVELLING`, `WORKING`, `RESTING`, `SLEEPING`, `IDLE`, ...); the meal phases (`BREAKFAST`, `MIDDAY_MEAL`, `HOME`) are also where `PopulationManager` serves the ration allocated at day start. S8 evening sub-slices inside HOME: evening meal (6 s), then workers `RESTING`, the household shopper `SHOPPING`, devout non-workers `WORSHIP` when the church is open, others `HOUSEHOLD_TASK` (until 13 s) then `SOCIALIZING`; `activity_key()` refreshes activities inside the same phase without re-serving meals.
- `weather_controller.gd` — `WeatherController`: seven weather types (clear, cloudy, rain, heavy rain, fog, snow, snowstorm) with seasonal weighted rolls (seeded, idempotent per season label), snow cover/wetness accumulation, visual modifier profiles and save/load.
- `worker_visual.gd` — `WorkerVisual` (`Node3D`): one villager/soldier body; instantiates the `CHR_*` model, plays `idle`/`walk`/work clips, walks toward targets, turns smoothly and hides at home while asleep.
- `worker_visual_manager.gd` — `WorkerVisualManager` (`Node3D`): one `WorkerVisual` per living Society person; picks the model by service status → age → job → sex; maps households to house doors and jobs to workplaces (fields, sawmill, stonecutter, builder yard, guard post), plus evening `SHOPPING` at the market and `WORSHIP` at the church; follows the daily routine and posts on-duty soldiers at the guard post; rebuilds on death/departure/save-load; distance-throttled updates from the camera focus.

## Conventions

- Activities are visual; meals eat the ration that `PopulationManager.begin_season()` took out of household stock at day start (breakfast 40%, packed midday 30%, evening 30%), so the season's food is consumed exactly once and the schedule itself never touches stock or money (Design Decisions §1, S7).
- Bodies are views of `PersonData` (`person_id`); Society and Military remain authoritative. Walking speed = `base x (0.8 + Speed / 250)` (Society System §10), children walk slower.
- Weather is visual state plus challenge input (severe winter detection); it never changes season settlement numbers.
