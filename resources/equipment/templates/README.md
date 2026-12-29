# resources/equipment/templates

Reusable `EquipmentTemplate` starting configurations (Military Equipment Production §4.2). Templates describe desired items per slot; they never create equipment.

## Contents

- `template_standard_issue.tres` — spear, gambeson, boots.
- `template_heavy_protection.tres` — sword, shield, mail shirt, iron helmet.
- `template_light_equipment.tres` — wooden club, leather boots.
- `template_guard_service.tres` — spear, shield, gambeson, iron helmet.

## Conventions

- `slots` maps a loadout slot `StringName` -> equipment definition id; bump `revision` when editing.
- Applying a template previews first; individual loadouts keep their own instance references and are never overwritten silently.
