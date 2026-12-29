# resources

Static, data-driven Godot `Resource` definitions.

## Contents

- `jobs/` — one `.tres` per job (Farmer, Woodcutter, Quarryman, Builder, Guard). See [jobs/README.md](jobs/README.md).
- `items/` — one `.tres` per durable item (clothing, tools, furniture). See [items/README.md](items/README.md).
- `equipment/` — military equipment definitions, production recipes, loadout templates and salvage recipes (M04). See [equipment/README.md](equipment/README.md).
- `military/` — service policy, military skills, soldier roles and training programs (M04). See [military/README.md](military/README.md).

## Conventions

- Definitions are static `.tres` resources; mutable runtime state stays in `RefCounted` objects, never in resource files.
