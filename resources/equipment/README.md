# resources/equipment

Static military equipment data (Military Equipment Production §3, §6, §11).

## Contents

- `*.tres` — 10 `EquipmentDefinition` resources: weapons (club, spear, sword, bow), wooden shield, gambeson, mail shirt, iron helmet, kettle hat (1 iron + 1 copper), leather boots.
- `recipes/` — one `ProductionRecipe` per equipment definition. See [recipes/README.md](recipes/README.md).
- `templates/` — 4 `EquipmentTemplate` resources. See [templates/README.md](templates/README.md).
- `salvage/` — one `SalvageRecipe` per equipment definition. See [salvage/README.md](salvage/README.md).

## Conventions

- Ids are snake_case `StringName`s matching the file name; market values are in hundredths of a coin; durability in points.
- Base attributes are `protection`, `attack`, `mobility`, `handling`; tags describe capabilities (melee, polearm, ranged, shield, light_armor, heavy_armor, helmet, boots), never soldier classes.
