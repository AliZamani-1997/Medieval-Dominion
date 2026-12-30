# resources/equipment/recipes

One `ProductionRecipe` per equipment definition (Military Equipment Production §6.3).

## Contents

- `recipe_weapon_club.tres` — wood 2, woodworking, 20 s.
- `recipe_weapon_spear.tres` — wood 2 + iron 1, woodworking, 30 s.
- `recipe_weapon_sword.tres` — iron 3, metalworking, 45 s.
- `recipe_weapon_bow.tres` — wood 2 + leather 1, woodworking, 35 s.
- `recipe_shield_wooden.tres` — wood 3, woodworking, 25 s.
- `recipe_armor_gambeson.tres` — cloth 2 + leather 1, textile, 30 s.
- `recipe_armor_mail.tres` — iron 5, metalworking, 70 s.
- `recipe_helmet_iron.tres` — iron 2, metalworking, 30 s.
- `recipe_helmet_kettle.tres` — iron 1 + copper 1, metalworking, 35 s.
- `recipe_boots_leather.tres` — leather 2, leatherworking, 20 s.

## Conventions

- `inputs` are goods from the government workshop store, consumed when a job starts.
- Quality = `quality_base + worker_quality_bonus * worker skill + workshop_quality_bonus * workshop quality`.
