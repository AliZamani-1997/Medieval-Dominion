# resources/animals

One `AnimalSpeciesDefinition` per species (Animal System §22). Loaded by `AnimalManager` from this folder.

## Contents

- `deer.tres` — herbivore, herd, forest; breeds in autumn; hunted for 18 meat + 2 hide; capacity 30.
- `boar.tres` — omnivore, solitary, woodland; breeds in spring (2–3 piglets); 26 meat + 2 hide; capacity 16.
- `rabbit.tres` — herbivore, grassland; breeds in spring and summer (2–4); 4 meat + 1 hide; capacity 40.
- `wolf.tres` — carnivore, pack, forest; winter breeder; can threaten workers and livestock (`threat_chance_per_season` 0.25); capacity 8.
- `cow.tres` — domestic; 6 food per season; capacity 12; domesticatable.
- `sheep.tres` — domestic; 2 food + 2 wool per season; autumn breeder; capacity 18.
- `chicken.tres` — domestic; 2 food per season; spring/summer breeder; capacity 24.

## Conventions

- `model_key` points at `res://assets/models/CHR_Animal_<Species>_A.glb`; `products` are per adult female per season (`food` goes to the owner household, other goods are logged in the season product ledger).
- Breeding seasons are `StringName`s from `SPRING`/`SUMMER`/`AUTUMN`/`WINTER`; an empty list means year-round.
