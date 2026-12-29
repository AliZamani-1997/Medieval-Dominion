# resources

Static, data-driven Godot `Resource` definitions.

## Contents

- `jobs/` — one `.tres` per job (Farmer, Woodcutter, Quarryman, Builder, Guard). See [jobs/README.md](jobs/README.md).
- `items/` — one `.tres` per durable item (clothing, tools, furniture). See [items/README.md](items/README.md).

## Conventions

- Definitions are static `.tres` resources; mutable runtime state stays in `RefCounted` objects, never in resource files.
