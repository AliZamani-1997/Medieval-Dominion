# report

Completed-work reports, one dedicated subfolder per task.

## Contents

- `m04-military/` — M04 military milestone report: Soldier System, Military Equipment System, integration, tests and verification. See [m04-military/README.md](m04-military/README.md).
- `m05-world-simulation/` — M05 world simulation report: Animal System (species, hunting, ecology, background populations, domestication, products, threats), weather controller, Challenge System (detection, random events, chains, responses, failure configuration), tests. See [m05-world-simulation/README.md](m05-world-simulation/README.md).
- `m06-graphics/` — M06 graphics report: town building export (medieval_town.py), environment prototype, weather visuals, quality presets, MultiMesh/distance updates, benchmark results and gate status. See [m06-graphics/README.md](m06-graphics/README.md).
- `m07-interface/` — M07 interface milestone report: roadmap addition, icon family, theme, main menu, settings, pause menu, HUD and icon-driven panels, tests and screenshots. See [m07-interface/README.md](m07-interface/README.md).
- `m08-living-village/` — M08 living-village report: character GLB export, worker body layer, daily-routine movement, service model swaps, tests and screenshots. See [m08-living-village/README.md](m08-living-village/README.md).
- `s0-audit/` — S0 audit and baseline for the New_Roadmap: project inventory, toolchain, test runner, benchmark baseline and document comparison. See [s0-audit/README.md](s0-audit/README.md).
- `s1-asset-pipeline/` — S1 asset pipeline slice: building material merge to 10 or fewer, LOD1 proxies, collision and navigation obstacles, 30-building profile and look check. See [s1-asset-pipeline/README.md](s1-asset-pipeline/README.md).
- `s2-foundations/` — S2 gate confirmation: EventBus, save migration hook, foundations gate test (clock, IDs, RNG, ledger conservation, save → load → save). See [s2-foundations/README.md](s2-foundations/README.md).
- `s3-founders-jobs/` — S3 gate confirmation: coin accounts, founder ranges over 30 seeds, Worker person_id and walk speed, five JobDefinition resources, star-rated assignment panel, assign-all-eight → walk/work → save/load flow. See [s3-founders-jobs/README.md](s3-founders-jobs/README.md).
- `s6-services/` — S6 services and first playable: school/church/healer, literacy/knowledge/religiousness drift, goals 20 and 50, society panel services row, tests. See [s6-services/README.md](s6-services/README.md).
- `s7-household-depth/` — S7 household depth: personal ration and packed food through the representative day, no double charging at season end, spoilage records and storage capacity, government-to-household workshop sales, the 14 Closed Living Economy §23.5 scenarios. See [s7-household-depth/README.md](s7-household-depth/README.md).
- `s8-production/` — S8 production and living standards: data-driven workshop recipes (planks, firewood, flour, bread, bricks), government workshops and panel, trader-limited sales, house condition decay and maintenance, housing score in living-standard tiers, personal needs and village quality-of-life indicators, full evening daily routines, and the near/distant equivalence gate. See [s8-production/README.md](s8-production/README.md).
- `s9-animals/` — S9 animals gate: species threat/feed/work profiles, herds and packs, behavior state machine, threat responses and one-time threat outcomes for livestock and workers, predation pressure, hunting yields, taming/pen/ownership/caretaker/feeding/controlled breeding/work, invariants, schema version, animal panel and HUD tab. See [s9-animals/README.md](s9-animals/README.md).
- `character-behaviour-core/` — Character Behaviour System core (new rule): rule skill, behaviour module (modes, priority layers, 0.5 s decision loop, data-driven job chains with blocked fallbacks, work share, energy/spirit, free time, bell, chronicle, ambitions, earned names, master and apprentice), society/scene/UI wiring, 278 behaviour checks and screenshot. See [character-behaviour-core/README.md](character-behaviour-core/README.md).
- `s11-combat-training/` — Character Behaviour System §5-§6 (S11): call to arms and militia eligibility, carried items → role, weapon/shield/armour tables and combat formulas, encounters with orders/stances/squads/formations, morale and fleeing/rallying, down/wounds/death/scars, guard-building training (places, cost, cap, instructor, decay, drill day), main/UI wiring, 317 checks and screenshot. See [s11-combat-training/README.md](s11-combat-training/README.md).
- `s10-industry/` — S10 industry chains: iron and copper smelting, leather tanning, cloth and linen weaving, forged tools that restock the market shelf, delivery of processed materials to the military armoury store, panel/wiring updates, 277 checks and screenshot. See [s10-industry/README.md](s10-industry/README.md).
- `item-icon-catalog/` — single-file complete item, resource and 3D-model art brief with all 65 existing SVG icons verbatim plus 76 ready-to-use new SVG drafts (goods, tools, clothing, furniture, equipment, combat gear, animals, crops, courses, planned resources), naming and installation rules. See [item-icon-catalog/README.md](item-icon-catalog/README.md).

## Conventions

- One subfolder per completed task, named descriptively in kebab-case.
- Each task subfolder contains its report as `README.md` plus any supporting artifacts.
- Reports never go into `docs/`, which is a read-only reference.
