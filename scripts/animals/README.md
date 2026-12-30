# scripts/animals

Animal System (M05, gate S9): species-driven wildlife and domestic animals, herds/packs, behavior, threats, hunting, husbandry, work and visuals.

## Contents

- `animal_species_definition.gd` — `AnimalSpeciesDefinition` (`Resource`): category, model key, life cycle, habitat capacity, attributes, threat profile (`aggression`, `fear_threshold`, `detection_range`, `defend_threshold`, `can_defend`, `can_attack_workers`, `can_attack_livestock`, `threat_chance_per_season`), breeding, domestication (`domesticatable`, `domestication_threshold`), husbandry (`feed_per_season`, `products`), work (`work_role`, `work_bonus`), hunting yields, background rates; `states()` / `supports_state()` derive the supported behavior states.
- `animal_data.gd` — `AnimalData` (`RefCounted`): stable `animal_id`, species, sex, age/birth season, attributes, condition, behavior state, `group_id`, `owner_id`, `custodian_person_id`, `work_role`, `breeding_allowed`, domestication state/habituation, pregnancy/sire, parents, simulation level, position, dictionary serialization.
- `animal_manager.gd` — `AnimalManager` (`Node`): species loading, spawning, hunting (`hunting_yields`, processed once, yields to household stock, leaves group), herds/packs (`groups`, `group_of`, `group_members`), scheduled behavior decisions (`update_animals`, `decision_updates`), `respond_to_threat`, `_create_threat` / `resolve_threat` (livestock and worker outcomes applied once), `predation_pressure`, season simulation (aging, feeding from the owner household, condition, mortality, breeding/gestation/births, domestic products, background populations with growth credit, threats), promotion/demotion keeping totals, taming (`attempt_tame` with age/health/condition), `pen_capacity`, `domestication_refusal_reason` / `domesticate`, `transfer_ownership`, `assign_caretaker`, `set_breeding_allowed`, `assign_work` / `clear_work` / `work_bonus`, `invariant_violations`, schema-versioned save/load.
- `animal_visual_manager.gd` — `AnimalVisualManager` (`Node3D`): one animated `CHR_Animal_*` body per living active animal, wandering and distance-throttled updates.

## Conventions

- Rules: `docs/rules/Medieval_Dominion_Animal_System.md` (`medieval-rule-animal-system` skill). Species values live in `res://resources/animals/*.tres`, never in the manager.
- Animal ids are never reused; an animal is never both alive and dead; births create one record per offspring; background + active totals reconcile on promotion/demotion; one group per wild social animal; hunting and products are recorded with their household and season; ownership and custody are separate fields; visual movement uses its own rng stream.
