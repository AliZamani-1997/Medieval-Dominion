# Medieval Dominion — Build Roadmap for the Coding Agent

Engine: Godot 4 (GDScript) · Assets: Blender (Python generators) · Renderer: GL Compatibility · Target hardware: GTX 950M class

---

## 0. How to work (read this first)

You are completing an existing game, not starting a new one.

1. **Inspect before you write.** Read the whole project and these documents before changing code.
2. **One stage at a time, in order.** Do not start a stage until the previous gate passes. Tracks marked *parallel* may run alongside.
3. **Extend what exists.** Do not rename, restructure or replace working systems without a reason you have reported.
4. **Test as you build.** Every rule that moves money, goods or people gets an automated test.
5. **Do not invent features.** If something is under *Not designed yet* (section 9), stop and ask.
6. **Report honestly.** Say what you ran, what passed, what failed and what you could not verify.
7. **Keep `docs/PROGRESS.md` current:** stage, finished tasks, open problems, decisions taken. Read it at the start of every session.

After each stage, stop and report:

```text
Stage:
Done:
Tests run and results:
Not verified:
Changed files:
Decisions I need from the owner:
```

### Which document wins

1. `Medieval_Dominion_Design_Decisions.md`
2. This roadmap (order of work)
3. The system document that owns the topic
4. Other documents

If the project has `Medieval_Dominion_Roadmap.md` (v0.1) or its own rules file, read it first. It was not available when this roadmap was written. Map its milestones onto the stages below and report every conflict before coding.

### Documents

| File (in `docs/`) | Owns |
|---|---|
| `Medieval_Dominion_Design_Decisions.md` | Settled conflicts, Blender/Godot split |
| `Medieval_Dominion_Society_System.md` | People, jobs, households, first economy, satisfaction |
| `Medieval_Dominion_Family_and_Generational_System.md` | Families, birth, inheritance, orphans |
| `Medieval_Dominion_Closed_Living_Economy.md` | Ledger, inventory, market, daily life, goods |
| `Medieval_Dominion_Resource_Economy.md` | Resources, recipes, production buildings |
| `Medieval_Dominion_Animal_System.md` | Wildlife and livestock |
| `Medieval_Dominion_Military_Equipment_Production_System.md` | Equipment, production, repair, salvage |
| `Medieval_Dominion_Soldier_System.md` | Soldiers and militia |
| `Medieval_Dominion_Challenge_System.md` | Events, crises, failure settings |
| `Graphics_1.md` | Graphics architecture and budgets |
| `Graphics.md` | Visual goals (within the limits of `Graphics_1.md`) |

---

## 1. Rules that always hold

**People**
- A person is data (`RefCounted`); the node on the map is only their body.
- Every person, household, animal and item has a stable ID that is never reused.
- Only adults (18+) can be partnered or have children. No close-kin couples.
- A soldier is the same person as the civilian, never a copy.
- Attributes are integers 0–100. Daughters and sons inherit equally. No job is locked by sex.

**Economy**
- All money is an integer in hundredths of a coin.
- All money moves through `transfer(from, to, amount, reason, reference_id)` and is logged.
- Coins enter or leave only through the trader (external account) or the documented starting treasury.
- Goods have one location at a time. Owner and holder are stored separately.
- No unlimited buyer. Unsold goods stay in stock.
- A season's food ration is consumed exactly once.

**Time**
- 1 season = 180 s at 1×, shown as one representative day. People and animals age 1 year per season.
- Everything follows one simulation clock that respects pause and speed.

**Data and saves**
- Definitions are `Resource` files. Runtime state is saved as versioned plain dictionaries, never as loaded resource files.
- Random outcomes use seeded generators whose state is saved.
- Load validates references and rules before the simulation advances.

**Graphics**
- GL Compatibility; no volumetric fog. Gameplay readability comes first.
- Visual code never changes simulation results.

---

## 2. Suggested structure

Adapt this to the existing project instead of creating a parallel one.

```text
scripts/core/        sim_clock, ids, rng, event_bus, save_system
scripts/economy/     ledger, treasury, inventory, market, trader
scripts/society/     person_data, household_data, population_manager, society_rules
scripts/family/      family_data, inheritance, care
scripts/production/  recipes, jobs, buildings
scripts/animals/     scripts/military/     scripts/challenges/
scripts/graphics/    scripts/ui/
resources/           jobs, goods, recipes, species, equipment, challenges
assets/              GLB files
materials/           generated shared materials
tools/               medieval_post_import.gd
tools_blender/       medieval_*.py
tests/               headless test scripts
docs/
```

Ownership: each system changes only its own data. Others send requests or events.

---

## 3. Stages

### S0 — Audit and baseline
- [ ] List scenes, autoloads, scripts, resources and what already works (including any combat, siege or building-health code).
- [ ] Confirm the Godot version (documents say 4.8), renderer and test setup. Add a headless test runner if there is none, without new plugins.
- [ ] Record FPS, frame time, draw calls and memory in a representative scene.
- [ ] Compare the project with these documents: exists / partial / missing / conflicting.

**Gate:** written audit and baseline, approved by the owner.

### S1 — Asset pipeline slice *(parallel with S2)*
- [ ] Run `blender -b --factory-startup -P medieval_export.py -- export`.
- [ ] Import `BLD_House_L2.glb` with `res://tools/medieval_post_import.gd`.
- [ ] Check scale, pivot, orientation and surface detail from the game camera. The script was tested headless on Godot 4.5 with this one house; it was never checked visually.
- [ ] Reduce materials per building to 10 or fewer by merging near-identical shades (now 16–41).
- [ ] Add LOD, collision and navigation obstacles.
- [ ] Profile 30 buildings on the target hardware.

**Gate:** the owner approves the look, and frame time is recorded and acceptable.

### S2 — Foundations
Read: Closed Economy §2–3, §23; Society §10.
- [ ] Simulation clock with pause, speed and a season-end event.
- [ ] Stable IDs, seeded RNG, event bus.
- [ ] Ledger and accounts (treasury, households, external trader).
- [ ] Inventory with ownership and transfer; finite market stock.
- [ ] Versioned save/load.

**Gate:** tests show that internal trade creates no money or goods, no account goes negative without credit, and save → load → save gives identical data.

### S3 — Founders and jobs (old M01, phases D–E)
Read: Society §2, §5, §10.
- [ ] Replace the single "Gold" value with coin accounts.
- [ ] Generate eight founders: age 18–25; born attributes 20–80; literacy 0–40; knowledge 10–40; religiousness 0–100.
- [ ] Link each `Worker` node to a `person_id`; walk speed = base × (0.8 + Speed / 250).
- [ ] `JobDefinition` resources: farmer, woodcutter, quarryman, builder, guard.
- [ ] Assignment panel with a star rating per job.

**Gate:** the player assigns all eight, they walk and work, and the state survives save/load.

### S4 — Households and first economy (M02a)
Read: Society §4–7, §9–10.
- [ ] Houses (capacity 5 / 6 / 8 by level) and household forming, with the refusal rules.
- [ ] Output = base × aptitude × skill × age × mood × modifiers. Base: 30 food, 20 wood, 15 stone.
- [ ] Farm multipliers: spring 0.5, summer 1.0, autumn 2.25, winter 0.25.
- [ ] Food 10 per adult and 5 per child per season; firewood 1 per house, 5 in winter.
- [ ] Prices 1 / 2 / 3, fees 0.2 / 0.5 / 1 (food / wood / stone), tax 10%, wage 25.
- [ ] Trader yearly limits 200 / 100 / 80; treasury 1,000; founders get 30 food, 8 wood, 0 coins.
- [ ] Purchases from households first, then government, then trader.
- [ ] Loans: lend, recall in part or full, unpaid debt takes half of income.

**Gate — first-year fixture** (annual totals): four two-adult households with jobs woodcutter+farmer, quarryman+farmer, builder+farmer, guard+farmer. All factors 1.0; no births, deaths or skill growth; ignore starting stock and the reserve rule; settle surplus for the year.
Expected coins saved: 101.6, 98, 96, 96. Treasury +44.4. New coins from the trader: 436.
The normal two-season reserve rule changes season-by-season sales. Do not bend the numbers to fit; report differences.

### S5 — Generations (M02b)
Read: Family §2–11, §15–17; Society §3–4.
- [ ] Aging, life stages, youth apprenticeship at 0.5 output.
- [ ] Pregnancy: 15% per season if the woman is 18–40, the house has room, a season of food is stored and satisfaction ≥ 40. Lasts one season. Max 6 births.
- [ ] Inheritance of attributes, then upbringing.
- [ ] New households take 20% of family savings by default.
- [ ] Death from 55 at (age − 54)% per season, modified by hunger, cold, illness and care.
- [ ] Estates, orphans, guardians, house closure.
- [ ] Kinship check (parent, child, sibling, first cousin) and newcomers when a house is empty and satisfaction ≥ 60.

**Gate:** a 200-season headless run with a simple auto-player (assigns jobs, pairs adults, builds houses) finishes with no invariant failure; inheritance keeps every hundredth.

### S6 — Satisfaction, services, first events (M02c)
Read: Society §8–9; Challenge §1–6, phases 1–2.
- [ ] Household satisfaction with its modifiers and thresholds.
- [ ] School, church, healer; literacy, knowledge, religiousness drift.
- [ ] Challenge core, event bridge, shortage and food-crisis detection, notifications.
- [ ] Optional goals at 20 and 50 people; failure conditions are configurable.

**Gate — first playable:** 30 minutes of play with real decisions, no blockers. **The owner playtests before any later stage.**

### S7 — Household depth
Read: Closed Economy phases B–D.
- [ ] Household budget, reserves and purchase decisions.
- [ ] Personal inventory; the representative day: ration leaves household stock, is eaten at meals or carried as packed food, and is not charged again at season end.
- [ ] Clothing and work tools with wear, repair and effects when missing.

**Gate:** the 14 scenarios in Closed Economy §23.5 pass.

### S8 — Production and living standards
Read: Resource stage 2; Closed Economy phases E–G.
- [ ] Data-driven recipes: planks, firewood, flour, bread, bricks.
- [ ] Workshops, furniture, house condition, living-standard tiers.
- [ ] Personal needs, full daily routines, near/distant simulation.

**Gate:** visible and off-screen households give equivalent economic results.

### S9 — Animals *(may start after S4)*
Read: Animal System §23–26; Resource stage 3.
- [ ] Phase 1: deer and boar, identity, needs, hunting, yields, save/load.
- [ ] Phases 2–3: reproduction, ecology, rabbit and wolf, herds, threats.
- [ ] Phase 4: domestication, pens, feed, milk, eggs, meat, wool.
- [ ] Phase 5: background populations and LOD.

**Gate:** the tests in Animal System §24 pass.

### S10 — Equipment and industry
Read: Resource stage 4; Equipment phases 1–4.
- [ ] Iron and copper chains, tools, leather, textiles.
- [ ] Equipment definitions and instances, slots, ownership.
- [ ] Loadouts, templates, attribute effects, workshop production.

**Gate:** inputs are consumed and outputs created exactly once.

### S11 — Soldiers (M04)
Read: Soldier System §29–31; Equipment phases 5–7.
- [ ] Soldier phases 1–3: service profiles, performance, skills, roles, training.
- [ ] Soldier phase 4: morale, needs, wages, militia compensation.
- [ ] Equipment durability and repair, citizen-owned gear, recovery and salvage.
- [ ] Soldier phases 5–6: loadouts, leave, discharge, death.

**Gate:** recruiting a worker removes their labour without duplicating the person or any item. Combat and units wait for their design (section 9).

### S12 — Full challenge system
Read: Challenge System phases 3–7.
- [ ] Random and simulation events, chains, recovery, difficulty profiles, history.

**Gate:** the checklist in Challenge §16 passes.

### S13 — World and visuals (includes M05)
Read: `Graphics_1.md`, then `Graphics.md`.
- [ ] Test region: terrain, road, water, trees, grass, rocks, village.
- [ ] Procedural regional maps in Godot, with chunking and MultiMesh.
- [ ] Characters and animals: skeletons, clips, attachable equipment.
- [ ] Lighting, day cycle, weather, seasons, water, particles.
- [ ] Low / Medium / High / Ultra presets.

**Gate:** all seven benchmark scenes in `Graphics_1.md` §17 are measured; 30 FPS or better on the target hardware.

*Start small visual improvements earlier, but do not mass-produce assets before the S1 gate.*

### S14 — Release quality
- [ ] Menus, settings, tutorial, management panels, tooltips.
- [ ] Balance passes with headless simulations and playtests.
- [ ] Long-run, large-village and save-migration tests.
- [ ] Export builds and test them on a clean machine.

**Gate:** no known crash or save-corrupting bug.

---

## 4. Asset track (Blender)

| Work | Status | Needed by |
|---|---|---|
| Buildings and farm fields to GLB | `medieval_export.py` made 114 files | S1 |
| Merge material shades | To do | S1 |
| One plant per crop and growth stage, for MultiMesh | To do (whole fields reach ~146k triangles) | S4 |
| Headless batch export for resources, trees, food plants | To do (panel export exists) | S4 |
| Animal export and animation check in Godot | Unverified | S9 |
| Character rigs, clips, detachable equipment | Unverified | S3 basic, S11 full |
| Terrain with animals and villagers | Not verified: did not finish in the test time limit | Preview only |
| Food plants in the preview world | Not placed | Preview only |
| Castles, walls, gates, bridges, mills, market, church, school, healer | No generator seen | S6, S8, S13 |

Use the triplanar import script on **static assets only**. On skinned characters and animals the pattern may slide during animation; give them UVs and textures, or plain materials.

---

## 5. Test checklist for every stage

- [ ] Project opens with no script errors.
- [ ] All earlier tests still pass.
- [ ] Money and goods totals reconcile.
- [ ] Save/load works in the middle of a season.
- [ ] Pause and speed changes do not change results.
- [ ] Same seed and same inputs give the same results.
- [ ] Frame time is recorded and compared with the baseline.

---

## 6. Defaults for open questions

Proposed values so work is not blocked. The owner may change any of them; keep them in data.

| Question | Default |
|---|---|
| Who pays for a new house? | Government materials and builder; family receives it free |
| New house cost | 40 wood + 20 stone |
| House upgrade cost (placeholder) | L2: 60 wood + 40 stone · L3: 80 wood + 60 stone |
| Loan interest | None, configurable |
| Child's inherited potential | Visible at birth |
| Empty village | Game over, can be disabled |

---

## 7. Definition of done for a feature

It follows its owning document, has tests, survives save/load, has a way for the player to see it, stays within the frame budget, and is recorded in `PROGRESS.md`.

---

## 8. Major risks

- **Scope.** Ship the S6 first playable before adding depth.
- **Performance.** Draw calls and agent count on weak hardware; profile every stage.
- **Economy balance.** Removing the trader puts producer families into debt; watch money supply in long runs.
- **Small founding population.** Without newcomers, legal couples run out in a few generations.

---

## 9. Not designed yet — ask before building

- Military units, commands, combat, sieges and destruction rules (unless the audit finds them in the project).
- Geography and map generation: biomes, rivers, resource placement.
- UI and UX design, art direction references.
- Audio and music.
- Content and balance for anything after the first production chains.
