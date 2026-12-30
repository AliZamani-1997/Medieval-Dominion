# resources/animals

One `AnimalSpeciesDefinition` per species (Animal System §22). Loaded by `AnimalManager` from this folder.

## Contents

- `deer.tres` — herbivore, herd (4), forest; breeds in autumn; 18 meat + 2 hide; capacity 30; fear 0.35.
- `boar.tres` — omnivore, solitary, woodland; breeds in spring (2–3 piglets); 26 meat + 2 hide; capacity 16; can defend above 0.5.
- `rabbit.tres` — herbivore, herd (5); breeds in spring and summer (2–4); 4 meat + 1 hide; capacity 40; fear 0.30.
- `wolf.tres` — carnivore, pack (4), forest; winter breeder; can threaten workers and livestock (`threat_chance_per_season` 0.25); defends at 0.6 and attacks at 0.8+; capacity 8.
- `cow.tres` — domestic; 6 food per season; eats 2 feed; work role `plow` (+10% farmer output); capacity 12; domesticatable.
- `sheep.tres` — domestic; 2 food + 2 wool per season; eats 1 feed; autumn breeder; capacity 18.
- `chicken.tres` — domestic; 2 food per season; eats 0.5 feed; spring/summer breeder; capacity 24.

## Conventions

- `model_key` points at `res://assets/models/CHR_Animal_<Species>_A.glb`; `products` are per adult female per season (`food` goes to the owner household, other goods are logged in the season product ledger).
- Breeding seasons are `StringName`s from `SPRING`/`SUMMER`/`AUTUMN`/`WINTER`; an empty list means year-round.
- Threat fields (`fear_threshold`, `detection_range`, `defend_threshold`, `can_defend`, `can_attack_*`, `threat_chance_per_season`) drive `respond_to_threat` and settlement threat rolls; `feed_per_season` is food eaten by an adult domestic animal per season; `work_role`/`work_bonus` define animal work.
