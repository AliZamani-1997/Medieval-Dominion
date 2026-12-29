# scripts/animals

Animal System (M05): species-driven wildlife and domestic animals, hunting, background populations and visuals.

## Contents

- `animal_species_definition.gd` — `AnimalSpeciesDefinition` (`Resource`): category, model key, life cycle, habitat capacity, attributes, threat/breeding/domestication/husbandry/hunting profiles, background rates.
- `animal_data.gd` — `AnimalData` (`RefCounted`): stable `animal_id`, species, sex, age/birth season, attributes, condition, behavior state, group/owner, domestication state, pregnancy/sire, parents, simulation level, position, dictionary serialization.
- `animal_manager.gd` — `AnimalManager` (`Node`): species loading, spawning, hunting (processed once, yields to household), season simulation (aging, condition, mortality, breeding/gestation/births, domestic products, background populations with growth credit, predator threats), promotion/demotion keeping totals, taming/domestication, save/load.
- `animal_visual_manager.gd` — `AnimalVisualManager` (`Node3D`): one animated `CHR_Animal_*` body per living active animal, wandering and distance-throttled updates.

## Conventions

- Rules: `docs/rules/Medieval_Dominion_Animal_System.md` (`medieval-rule-animal-system` skill). Species values live in `res://resources/animals/*.tres`, never in the manager.
- Animal ids are never reused; an animal is never both alive and dead; births create one record per offspring; background + active totals reconcile on promotion/demotion; hunting and products are recorded with their household and season.
