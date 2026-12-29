# scripts/items

Durable item model (Closed Living Economy §7–9, §21): clothing, tools and household goods.

## Contents

- `item_definition.gd` — `ItemDefinition` (`Resource`): item id, category (`clothing` / `tool` / `furniture`), clothing slot, base price, durability, wear per season, warmth, comfort.
- `item_instance.gd` — `ItemInstance` (`RefCounted`): one physical item with owner household, custodian person, condition, durability, quality and equipped slot.

## Conventions

- Definitions live in `resources/items/`; runtime instances are held by `PopulationManager.items` and saved with the society state.
- An item exists in exactly one place: owned by one household and carried/worn by at most one person.
