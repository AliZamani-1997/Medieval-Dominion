# Medieval Dominion — Initial Game Roadmap

**Status:** Initial plan (v0.1), 2026-12-29
**Engine / tools:** Godot 4.8 (`C:\Godot_v4.8`), Blender 5.3 (`C:\Program Files\Blender Foundation\Blender 5.3`)
**Renderer target:** GL Compatibility on GTX 950M-class hardware; depth fog only, no volumetric fog (per `docs/rules/Medieval_Dominion_Design_Decisions.md`)
**Precedence:** `docs/rules/Medieval_Dominion_Design_Decisions.md` wins any conflict; rule skills `medieval-rule-*` enforce each system's invariants.
**Note:** older rule documents refer to `Medieval_Dominion_Roadmap.md`; this file is the current roadmap at `docs/roadmap/Roadmap.md`.

---

## 1. Current snapshot

**Already in the repository**
- 17 Blender asset generators in `tools/blender/`: houses (L1–L3), farm fields with crops and growth stages, sawmill, stonecutter, gold/iron/stone mines, raw materials (clay, reed, coal), trees (5 levels, 4 states, wind), food plants, villagers, character creator, 18 skinned/animated animals, preview terrain world.
- Batch export `tools/blender/medieval_export.py` for `BLD_House_L*`, `BLD_Sawmill_L*`, `BLD_Stonecutter_L*`, `BLD_Farm_<Crop>_L<level>_S<stage>`.
- Godot post-import script `godot_tools/medieval_post_import.gd` (shared materials in `res://materials/`, triplanar noise normal maps from `surface_bump` / `surface_scale`).
- Design references: `docs/architecture/Graphics.md`, `docs/architecture/blender_godot_task_split.md`, `docs/quality/Graphics.md`, 9 rule documents in `docs/rules/`, `docs/tools/Game Dev Tools.md`.

**Not built yet**
- No Godot project (`project.godot` missing), no scenes, no GDScript gameplay code, no imported assets.
- No single-plant crop export (batch export still writes whole farm fields — testing only).
- Missing asset categories: castles/defensive structures, church, school, healer hut, market/storage, bridge, mill/bakery, blacksmith.

---

## 2. Milestones

Each milestone is complete only when its exit criteria pass inside the running game, with automated invariant tests and a save/load round-trip.

### M00 — Foundation and asset pipeline
**References:** `docs/architecture/Graphics.md` §4, §16, Phase 1; `docs/architecture/blender_godot_task_split.md`; Design Decisions §2–3.
**Build**
- Create the Godot 4.8 project (`project.godot`, GL Compatibility), `res://tools/medieval_post_import.gd` enabled, folder layout for `scripts/`, `scenes/`, `resources/`, `materials/`, `assets/`.
- Run `medieval_export.py` into an export folder, import the `BLD_*` GLBs, verify scale (1 unit = 1 m), ground-centre pivot, applied transforms, no ground plate/camera/lights.
- Isometric camera (fixed gameplay angle, zoom levels, no terrain/building clipping, no motion blur), pause and time-scale controls.
- Save/load skeleton with schema version.
**Exit**
- House L1–L3, sawmill, stonecutter and farm fields import correctly; materials are shared from `res://materials/` and rebuild after deleting that folder and reimporting.
- 20 imported buildings render at 60 FPS on GTX 950M-class hardware.
- First playable scene runs from the editor and an exported build.

### M01 — Society MVP: people, jobs, seasons
**References:** `medieval-rule-society-system`; Society System §1–§11; Design Decisions §1.
**Build**
- Season = 180 s at 1x (one representative day); people age 1 year per season.
- Coins as separate accounts (treasury plus one per family) using a single integer-hundredths `transfer(from, to, amount, reason)` ledger.
- Eight founders (four couples) as `PersonData` `RefCounted` objects; `Worker` nodes linked by `person_id`; job assignment panel showing per-job fit.
- MVP jobs: Farmer (land), Woodcutter (forest), Quarryman (quarry), Builder (wage), Guard (wage); output formula with aptitude, skill, age, mood, devout and pregnancy modifiers; base outputs 30 food / 20 wood / 15 stone per season.
- MVP resources: food, wood, stone; prices 1/2/3; fees 0.2/0.5/1; sales tax 10%; public wage 25; trader yearly limits 200/100/80; new house 40 wood + 20 stone + builder work; farm season multiplier 0.5 / 1.0 / 2.25 / 0.25.
- Buildings placed from Blender assets: houses L1–L3 (capacity 5/6/8), farm fields, sawmill, stonecutter, quarry.
- Season cycle: consumption -> sales, tax, fees -> wages and loan repayments -> satisfaction, skill, literacy -> aging, births, deaths, arrivals.
- Goals: reach 20 people, then 50; game lost if the village empties.
**Exit**
- A full season loop is playable from four couples to 20+ people.
- First-year table reproduces exactly; total coins change only through the trader.
- No close relatives share a household; nobody under 18 is partnered; no one works and sleeps simultaneously.

### M02 — Households, family and generations
**References:** `medieval-rule-family-generational-system`; Society System §4, §8; Closed Living Economy Phase B.
**Build**
- Households, house assignment, food (10 per adult, 5 per child) and firewood (1 per season, 5 in winter) consumption, reserves (two seasons of food, winter wood), budget, loans (lend/call in, half of income to repayment when unpaid), fixed-price trader.
- Aging, births (15% per season when woman 18–40, house has room, one season of food stored, satisfaction 40+; max 6 per couple), deaths from 55 at (age - 54)% plus modifiers, kinship rules (parent–child and siblings never; first cousins blocked by default), newcomers when a house is empty and average satisfaction is 60+.
- Equal inheritance for daughters and sons: surviving partner keeps home and money; debts paid first; remaining estate split equally; minors' shares held for their support; no heirs -> treasury.
- Household satisfaction (starts 70, moves a quarter toward 70 plus modifiers; thresholds 50 / 40 / 20) and public buildings: school, church, healer's hut.
**Exit**
- Three or more generations run with all 20 family invariants holding.
- Save/load preserves family tree, households, ownership and inheritance consistency.

### M03 — Closed living economy and daily life
**References:** `medieval-rule-closed-living-economy`; Closed Living Economy Phases A–G and §23.
**Build**
- Phase A: economic correctness, ledger and provenance for every money and goods change.
- Phase B–C: household budget and reserves; personal inventory; packed food transferred from household stock before consumption.
- Phase D: clothing slots (`BODY_CLOTHING`, `OUTER_CLOTHING`, `FOOTWEAR`, `HEADWEAR`, `GLOVES`, `ACCESSORY`), condition and durability, required/optional work tools.
- Phase E–F: durable home goods, living-standard tiers, multidimensional satisfaction.
- Phase G: visual daily routine (breakfast 20 s, travel and morning work 60 s, meal 20 s, work 40 s, home 20 s, sleep 20 s) without double-counting seasonal consumption.
**Exit**
- All currency, inventory, production and simulation invariant tests from §23 pass.

### M04 — Military: soldiers, equipment and militia
**References:** `medieval-rule-soldier-system`; `medieval-rule-military-equipment-production`; Soldier System Phases 1–6; Equipment Phases 1–8.
**Build**
- Soldier service profile attached to an existing `person_id` (never a second person record); professional army and citizen militia, recruitment from the village population, service lifecycle, attributes, performance model, skills, roles, training, morale, wages and compensation.
- Equipment definitions and instances, templates and customization, workshop production jobs, citizen-owned equipment, durability, repair, battlefield recovery (no duplication), salvage, economic ledger entries.
- Unit membership and command stay with the future Military Unit System; near and distant simulation share identity and state.
**Exit**
- All soldier and equipment invariants pass; recruiting the best woodcutter measurably lowers wood output.
- Recovery/salvage duplication tests and save/load invariants pass.

### M05 — World simulation: animals, weather and challenges
**References:** `medieval-rule-animal-system`; `medieval-rule-challenge-system`; Animal System Phases 1–5; Challenge System Phases 1–7; Graphics quality §6.
**Build**
- Animals: Phase 1 MVP (identity, species resources, needs, basic behaviour, hunting), Phase 2 ecology and reproduction including background population simulation, Phase 3 advanced behaviour and threats, Phase 4 domestication and husbandry products, Phase 5 optimization.
- Weather and seasons: clear, cloudy, rain, heavy rain, fog, snow, snowstorm; spring, summer, autumn, winter; wet surfaces, snow accumulation, depth fog only; gameplay readability preserved.
- Challenges: sandbox with no mandatory objectives; hybrid simulation and random events; categories, dynamic severity, dependency chains without infinite loops, player responses, configurable failure with Game Over optional, difficulty profiles, notifications.
**Exit**
- Off-screen population simulation stays stable and reconciles totals on promotion/demotion.
- Challenge save/load does not duplicate events or effects; seasons visibly change the world.

### M06 — Graphics, presentation and performance
**References:** `docs/architecture/Graphics.md` Phases 2–6; `docs/quality/Graphics.md`; Design Decisions §3.
**Build**
- Phase 2 environment prototype: terrain, grass and trees, rocks, road, pond or river, small settlement, one defensive structure.
- Phase 3 character and equipment pipeline: one soldier base, shared skeleton and animation set, attachment points, armor/weapon combinations, one civilian, one animal, distance-based visual updates.
- Phase 4 lighting and shadows, atmosphere, weather and seasonal visuals, water, fire/smoke/battlefield effects.
- Phase 5 quality presets Low/Medium/High/Ultra with persisted user settings and conservative hardware recommendations.
- Phase 6 optimization: LOD, MultiMesh instancing, culling, shadow tuning, resource loading and memory control.
- Budgets: buildings L1 14k–19k triangles / 16–22 materials, L2 26k–31k / 34–39, L3 44k–58k / 35–41; farm field about 146k / 10; merge near-identical colour shades to 10 or fewer materials per building; export single crop plants for MultiMesh instead of whole fields.
**Exit**
- Benchmark scenes (open terrain, dense forest, small village, large settlement, military formation, active battlefield, mixed scene) are measured by frame time.
- Frame-time goals: 30–60 FPS entry-level, 60 FPS mid-range, 60–120 FPS high-end; every preset validated in the same scenes.

### M07 — Game interface: menus, HUD and icons
**References:** `medieval-naming-conventions`; `medieval-rule-design-decisions` (GL Compatibility); `medieval-rule-closed-living-economy` (UI submits validated commands only).
**Build**
- Shared UI theme (palette, panel/button styles, type variations) and an SVG icon family in `assets/ui/icons/` covering resources, jobs, seasons, time controls, soldier roles/readiness, equipment and menu actions.
- Main menu scene (`scenes/main_menu.tscn`, project main scene): title crest, New Game, Continue (enabled only when a save exists), Settings and Quit with icon-labelled buttons.
- Pause/system menu on `Esc`: Resume, Save, Load, Settings, Main Menu, Quit; pauses the simulation clock while open and restores the previous state.
- Settings (default game speed, fullscreen, FPS counter) persisted with `ConfigFile` under `user://settings.cfg`.
- In-game HUD: top bar with season icon and progress, year/season, coins, population and soldier counts, pause/speed/end-season icon buttons; side tabs toggling the society and military panels; compact toast notifications instead of a text log.
- Icon-driven society and military panels: icon + value chips for stocks, mood, living standard, wages, readiness and roles; tooltips on every icon-only control; panels open/close from HUD tabs or hotkeys (`C`, `M`).
- All UI actions call validated manager commands; UI code never edits simulation records directly.
**Exit**
- Main menu → New Game → HUD → icon panels → Save → Main Menu → Continue restores the same state; the `Esc` pause menu is usable from the keyboard alone.
- No screen relies on a wall of text: every HUD value and panel row has an icon and every icon-only button has a tooltip.
- Headless UI test (`tests/test_ui.gd`) passes: icons load, settings round-trip, menu signals, HUD/time controls, pause menu and panel toggles.
- Main menu and HUD screenshots are captured for visual QA.

### M08 — Living village: villager and soldier visuals
**References:** `medieval-blender-assets`; `medieval-naming-conventions`; `medieval-rule-society-system` (§10 `Worker` node); `docs/architecture/Graphics.md` §5.3; `docs/architecture/blender_godot_task_split.md`.
**Build**
- Export a curated character set from the existing Blender character generators (`tools/blender/medieval_character.py` via `medieval_character_export.py`) as `CHR_*` GLBs in `assets/models/`: male/female/child civilians, job models with tools (farmer, woodcutter, quarryman, builder, guard), `CHR_Soldier_Infantry_Base` and `CHR_Militia_Spear_Base`, with `idle`, `walk` and work/guard clips; decimated to a game-ready triangle budget.
- `WorkerVisual` bodies (one per living Society person) managed by `WorkerVisualManager`: model chosen by service status (professional soldier / militia), then age (child), then job, then sex; no second person record, identity stays `person_id`.
- Daily routine visuals: walk between the home door and the workplace (field, sawmill, stonecutter, builder yard, guard post) during travel, play the job work clip while working, idle/eat at home, hide indoors while sleeping; walking speed follows Society System §10 (`base x (0.8 + Speed / 250)`).
- Service integration: recruitment/mobilization swaps to the soldier/militia model and posts the soldier at the guard post; leave sends them home; discharge/demobilization restores the civilian model; death and departure remove the body; save/load rebuilds bodies from the loaded Society state.
- Headless visual test (`tests/test_visuals.gd`) and village screenshots.
**Exit**
- Eight founders are visible in the world at game start and move, work and sleep with the daily routine; assigning jobs, recruiting soldiers and mobilizing militia change their bodies immediately.
- All character GLBs stay within the game-ready budget (about 19–23k triangles, 11–15 materials each) and load with `idle`/`walk` clips.
- `tests/test_visuals.gd` passes and the earlier suites stay green.
- Village and soldier screenshots are captured for visual QA.

---

## 3. Parallel tracks

### Content and asset track
- Reuse existing generators in `tools/blender/` first; organize scripts by category (`characters/`, `buildings/`, `natural_resources/`, `world/`, `pipeline/`, `wanted/`).
- Close the known gaps through `tools/blender/wanted/<item>.md` request files: single-plant crop export, castles and defensive structures, church, school, healer hut, market/storage, bridge, mill/bakery, blacksmith, plus any visual variant a milestone needs.
- Keep asset names to `medieval-naming-conventions` and the hand-off contract (`BLD_<Type>_L<level>`, GLB, 1 unit = 1 m, pivot on ground, no ground plate/camera/lights).

### Engineering and quality track
- Every milestone ships automated invariant tests for the rule systems it touches, a save/load round-trip test, updated folder READMEs, and a task report under `report/<task-name>/`.
- All project skills apply at all times (`medieval-project-skills` index); `docs/` stays read-only and any documentation change is asked explicitly first.
- Keep new simulation systems data-driven (Godot `Resource` definitions, separate runtime state) and event-driven where rules require it.

---

## 4. Milestone summary

| Milestone | Focus | Primary rule skills | Exit signal |
| --- | --- | --- | --- |
| M00 | Godot project, asset pipeline, camera | `medieval-blender-assets`, `medieval-naming-conventions` | Imported buildings run at 60 FPS |
| M01 | People, jobs, seasons, coins | `medieval-rule-society-system`, `medieval-rule-design-decisions` | First-year table reproduces; 20+ people |
| M02 | Households, family, inheritance | `medieval-rule-family-generational-system` | 3 generations, 20 invariants pass |
| M03 | Closed economy and daily life | `medieval-rule-closed-living-economy` | §23 invariant suites pass |
| M04 | Soldiers, equipment, militia | `medieval-rule-soldier-system`, `medieval-rule-military-equipment-production` | Soldier/equipment invariants pass |
| M05 | Animals, weather, challenges | `medieval-rule-animal-system`, `medieval-rule-challenge-system` | Population simulation and challenges stable |
| M06 | Graphics and performance | `docs/architecture/Graphics.md`, `docs/quality/Graphics.md` | Benchmark scenes hit frame-time goals |
| M07 | Game interface: menus, HUD, icons | `medieval-naming-conventions`, `medieval-rule-design-decisions` | Menu → game → panels flow works; UI smoke test passes |
| M08 | Living village: villager and soldier visuals | `medieval-blender-assets`, `medieval-rule-society-system` | Villagers and soldiers visible, animated, synced with Society/Military; visual test passes |

## 5. Later / not in the initial roadmap
- Military Unit System (unit organization, command hierarchy) beyond the integration boundary.
- Advanced personality traits, supply-and-demand market, full weather simulation, and additional content beyond the listed milestones.
