# scripts/military/equipment

Military Equipment System (Military Equipment Production §1–§15).

## Contents

- `equipment_definition.gd` — `EquipmentDefinition` (`Resource`): category, slots, tags, base attributes, value, durability, wear, repair and salvage profile ids.
- `equipment_instance.gd` — `EquipmentInstance` (`RefCounted`): unique id, quality, durability, owner vs custodian, location, status, repair history.
- `equipment_loadout.gd` — `EquipmentLoadout`: per-person slot -> instance ids, template reference, missing slots, validation state.
- `equipment_template.gd` — `EquipmentTemplate` (`Resource`): reusable slot -> definition configuration with revision.
- `equipment_rules.gd` — `EquipmentRules`: condition bands, quality/condition factors, loadout attribute summary.
- `production_recipe.gd` — `ProductionRecipe` (`Resource`): inputs, workshop type, duration, quality profile.
- `production_job.gd` — `ProductionJob`: status, progress, workers, batch, single-output guard.
- `repair_order.gd` — `RepairOrder`: status, materials, cost, duration, applied guard.
- `salvage_recipe.gd` — `SalvageRecipe` (`Resource`): material outputs per definition.
- `equipment_manager.gd` — `EquipmentManager` (`RefCounted`): definitions/instances registry, loadouts/templates, government store (materials: wood, stone, iron, copper, leather, cloth; `MATERIAL_PRICES`), production, durability, repair, recovery registry, salvage, citizen purchase from market stock, government-to-household sale of stored workshop items (`sell_instance_to_household`), invariant check, save/load.

## Conventions

- Every active item exists in exactly one location; ownership (`owner_type`/`owner_id`) and custody (`custodian_person_id`) are separate.
- Instance ids are never reused; salvaged/lost items keep their record and cannot be reused.
- Production and repair advance only with positive simulation seconds; completed jobs and repairs are idempotent across advance and save/load.
- Definitions live in `res://resources/equipment/`; runtime state is saved by `EquipmentManager.to_dict()`.
