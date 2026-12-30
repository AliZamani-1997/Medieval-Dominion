# resources

Static, data-driven Godot `Resource` definitions.

## Contents

- `jobs/` — one `.tres` per job (Farmer, Woodcutter, Quarryman, Builder, Guard). See [jobs/README.md](jobs/README.md).
- `items/` — one `.tres` per durable item (clothing, tools, furniture). See [items/README.md](items/README.md).
- `equipment/` — military equipment definitions, production recipes, loadout templates and salvage recipes (M04). See [equipment/README.md](equipment/README.md).
- `military/` — service policy, military skills, soldier roles, training programs (M04) and `combat/` (S11 combat policy, weapon/shield/armour tables, training courses, guard buildings). See [military/README.md](military/README.md).
- `animals/` — seven `AnimalSpeciesDefinition` resources (deer, boar, rabbit, wolf, cow, sheep, chicken) for M05. See [animals/README.md](animals/README.md).
- `challenges/` — ten `ChallengeDefinition` resources (simulation, random, positive and chain challenges) for M05. See [challenges/README.md](challenges/README.md).
- `production/` — five `WorkshopRecipe` resources for the civilian chains (planks, firewood, flour, bread, bricks) for S8. See [production/README.md](production/README.md).
- `behaviour/` — six `JobChain` resources (farmer, woodcutter, quarryman, builder, guard, hunter) with `JobStep` sub-resources for the Character Behaviour System. See [behaviour/README.md](behaviour/README.md).

## Conventions

- Definitions are static `.tres` resources; mutable runtime state stays in `RefCounted` objects, never in resource files.
