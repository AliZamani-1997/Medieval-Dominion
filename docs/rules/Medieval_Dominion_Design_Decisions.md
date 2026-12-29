# Medieval Dominion — Design Decisions

**Precedence:** where any other document disagrees with this one, this one wins. All numbers are starting values for playtesting.

## 1. Rule conflicts, settled

| Topic | Decision |
|---|---|
| Time | 1 season = 180 s at 1× = one visible "representative day". People and animals age 1 year per season |
| Daily routine | Visual only: breakfast 20 s, travel and morning work 60 s, meal 20 s, work 40 s, home 20 s, sleep 20 s |
| Accounting | A season's ration is consumed exactly once. At first this happens at season end. With personal inventories, it leaves household stock at the start of the representative day and is eaten at that day's meals (packed food included); season end does not charge it again. Wages, tax, fees and satisfaction settle at season end |
| Goals and failure | 20 and 50 people are optional milestones. Failure conditions, including an empty village, are configurable |
| Attributes | Integers 0–100 everywhere |
| Born with | Strength, speed, technical, intellect, resilience (covers stamina, health and physical resilience). Learning potential = intellect |
| Learned or cultural | Literacy, knowledge, job skills, religiousness. Personality traits come after the MVP |
| Genetic formula | The Society System formula, using both parents |
| Sex profiles | Mean offsets in a Resource: males +5 strength, females +5 religiousness, each applied once. No job, property or inheritance limits |
| Religiousness | 0.6 × same-sex parent + 0.4 × other parent, ±10, plus the sex offset |
| Partnering | The player proposes. Refused only for close kin, age under 18, or a religiousness gap over 70; a gap over 50 costs satisfaction |
| Children | At most 6 births per couple. House capacity by level: 5 / 6 / 8 residents |
| Child work | 0–13: no output (chores are visual). 14–17: apprentice at 0.5 output |
| Inheritance | A surviving partner keeps the home and money. After both die: pay debts, then equal shares to all children. No inherited debt beyond assets. Leftover hundredths go one each by PersonID. No heirs: treasury |
| Orphans | Stay in the family home with a guardian (relative first, else government). Their shares are held for their support; the treasury covers only the shortfall |
| Money | Integers, in hundredths of a coin. The household owns it; a family record holds no balance |
| Gold and wood | Coins are money; gold ore is a resource. In the MVP, wood is burned directly; separate firewood comes later |
| Renderer | GL Compatibility on GTX 950M-class hardware. No volumetric fog; use depth fog |

## 2. Blender and Godot: who does what

| Work | Blender | Godot |
|---|---|---|
| Shapes, proportions, pivots | Owns | — |
| Base colour, roughness, metallic | Owns (one value per material) | Uses as imported |
| Surface detail (bumps, grain) | Writes `surface_bump` / `surface_scale` | Rebuilds it with triplanar noise normal maps |
| Skeletons and animation clips | Owns | Plays and blends them |
| Damage and upgrade variants | Models them | Swaps them from game state |
| Terrain, forests, placement | Preview only (`medieval_terrain.py`) | Owns procedural generation |
| Crops, grass, repeated trees | One plant or cluster per growth stage | Places them with MultiMesh |
| Lights, sky, weather, water, effects | — | Owns |
| LOD, culling, collision, navigation | Simplified meshes where automatic LOD fails | Owns |
| Game rules and UI | — | Owns |

### Hand-off contract

- Format GLB, 1 unit = 1 m, pivot on the ground at the plot centre, transforms applied.
- Names: `BLD_<Type>_L<level>`; farms add crop and stage.
- No ground plate, camera or light in an asset.
- Godot import script: `res://tools/medieval_post_import.gd`; shared materials go to `res://materials/`.
- Delete `res://materials/` and reimport after changing a material rule.

## 3. Measured budgets and remaining work

| Asset | Triangles now | Materials now |
|---|---|---|
| Buildings, level 1 | 14k–19k | 16–22 |
| Buildings, level 2 | 26k–31k | 34–39 |
| Buildings, level 3 | 44k–58k | 35–41 |
| Largest farm field | about 146k | about 10 |

Each material is at least one draw call, so merge near-identical colour shades (target: 10 or fewer per building). Export single crop plants for MultiMesh instead of whole fields. Do both before placing many buildings.

The farm field exports are fine for testing, but not for final use.
