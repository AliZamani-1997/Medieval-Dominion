# M05 — World simulation: animals, weather and challenges

**Date:** 2026-12-29
**Status:** Completed (core scope; optimisation items noted under open items)

## Requested

Complete our own roadmap (`docs/roadmap/Roadmap.md`) first before adopting the new roadmap: this report covers **M05 — World simulation: animals, weather and challenges**. The new `tools/blender/medieval_town.py` generator was reused for the settlement assets (see M06 report).

## Done

- **Animal System** (`scripts/animals/`, `resources/animals/` 7 species):
  - `AnimalSpeciesDefinition` resources for deer, boar, rabbit, wolf, cow, sheep, chicken (life cycle, habitat capacity, attributes, threat/breeding/domestication/husbandry/hunting profiles, background rates).
  - `AnimalData` with stable `animal_id`, sex, age/life stage, health/strength/speed/defense, hunger/condition, behavior state, group/owner, domestication state, parent ids/sire, pregnancy, simulation level, position.
  - `AnimalManager`: spawning with unique ids, hunting (processed once, meat to the household food stock, hide, hunting log), season simulation (aging, condition, natural mortality, breeding seasons, gestation, births with parent ids, domestic products — food to owner household and wool/food logged), background populations of the distant wilds with growth credit and winter mortality, promotion/demotion preserving totals, taming/habituation and domestication keeping identity, predator threat rolls, save/load.
  - `AnimalVisualManager` with 7 exported `CHR_Animal_*` GLBs (attack/die/eat/idle/run/walk clips), wandering movement and distance-throttled updates.
- **Weather** (`scripts/simulation/weather_controller.gd`): seven weather types (clear, cloudy, rain, heavy rain, fog, snow, snowstorm), seasonal weighted rolls (seeded, idempotent per season label), snow cover and wetness accumulation/melting, visual modifier profiles, save/load.
- **Challenge System** (`scripts/challenges/`, `resources/challenges/` 10 definitions):
  - `ChallengeDefinition`, `ChallengeInstance`, `DifficultyProfile`, `ChallengeManager`.
  - Simulation detection: food shortage, severe winter (weather), tool shortage, low satisfaction, predator threat (animals) — with dynamic severity (Minor..Critical), escalating/stabilizing statuses and automatic resolution.
  - Random events with eligibility gates (population, season, weather, treasury), cooldown, weight × difficulty frequency, max concurrent, positive opportunities (trader caravan, bountiful harvest) and bandit raids.
  - Bounded dependency chains (`food_shortage → economic_pressure → social_unrest`, `low_satisfaction → social_unrest`) with ancestor cycle guard and `max_chain_depth`.
  - Player responses applied once per instance through domain APIs: treasury transfers to the trader (`challenge_response`), external food/wood relief purchases (`challenge_food_purchase` / `challenge_wood_purchase` via `PopulationManager.challenge_food_relief/challenge_wood_relief`).
  - Configurable failure categories (survival/economic/military/social) with grace periods, recovery reset, immediate empty-village survival failure, no-game-over mode; event history; deterministic seeded replay; idempotent save/load.
- **UI and integration:** `ChallengePanel` (active challenges by severity with descriptions and response buttons, HUD tab `K`), `GameOverPanel` (Load Last Save / Main Menu), HUD weather chip with four new weather icons, exclusive panel tabs, toasts for challenge start/resolve/game over, `main.gd` season pipeline (`society → animals → weather → challenges`), save/load of weather/animals/challenges.
- **Tests:** `tests/test_animals.gd` (69), `tests/test_weather.gd` (23), `tests/test_challenges.gd` (85); `tests/test_ui.gd` updated for 62 icons, 4 settings rows and the third panel tab (117).
- **Screenshots:** `screenshots/main_m06_challenges.png` shows the live challenges panel; animals visible in `main_m06_village.png`.

## Verification

- `test_animals.gd`: `RESULT checks=69 failures=0`
- `test_weather.gd`: `RESULT checks=23 failures=0`
- `test_challenges.gd`: `RESULT checks=85 failures=0`
- Earlier suites unchanged and green: society 315, family 100, economy 90, military 421, ui 117, visuals 109.
- `godot --headless --path . res://scenes/main.tscn --quit-after 10` runs cleanly.

## Docs touched

- None. (`docs/` was read only.)

## Open items / Next steps

- Animal Phase 5 polish: animal LOD meshes, large-map population stress tests, animal management UI.
- Weather: day/night cycle and rain wetness on building materials not done (ground tint + snow cover + fog/sun/particles only).
- Challenge UI: no separate detail/history screen (the panel lists active challenges and responses; history is kept in `event_history`).
- New roadmap mapping (next): S6-lite services are now visible as buildings (school, church, healer, market, smithy, mill, bakery, builder yard, guard keep) but the `has_school/has_church/has_healer` flags are not yet driven by them; S8 production chains and S12 full challenge content remain.
