# resources/equipment/salvage

One `SalvageRecipe` per equipment definition (Military Equipment Production §11). Outputs scale with condition (`0.5 + 0.5 * condition`).

## Contents

- `salvage_weapon_club.tres`, `salvage_weapon_spear.tres`, `salvage_weapon_bow.tres`, `salvage_shield_wooden.tres` — 1 wood.
- `salvage_weapon_sword.tres`, `salvage_helmet_iron.tres`, `salvage_helmet_kettle.tres` — 1 iron (the kettle hat's copper brim is not recovered).
- `salvage_armor_mail.tres` — 2 iron.
- `salvage_armor_gambeson.tres` — 1 cloth.
- `salvage_boots_leather.tres` — 1 leather.

## Conventions

- `outputs` are base material units at full condition; salvaged instances are retired forever and cannot be salvaged again.
