# Medieval Dominion — Animal System
## Technical Design Specification

**Document:** `Medieval_Dominion_Animal_System.md`  
**Version:** 1.0  
**Status:** Design baseline  
**Engine:** Godot 4.x  
**Language:** GDScript  
**Related systems:** World Geography, Resource Economy, Society, Navigation, Construction, Time and Seasons

---

## 1. Purpose and Design Goals

The Animal System defines wildlife and domesticated animals as persistent living entities within the regional world of Medieval Dominion.

Animals are not merely harvestable resource objects. They have individual identities, biological attributes, needs, behavior, life stages, relationships, and interactions with the environment and the player.

The system must support:

- Individual animals with unique identities and attributes.
- Male and female animals.
- Mating, pregnancy, birth, growth, and natural population change.
- Individual health, strength, stamina, and physical condition.
- Species-specific behavior, including fleeing, defending, and attacking.
- Hunting as the first available player interaction.
- Gradual taming and domestication for eligible species.
- Domesticated animal ownership, care, breeding, products, and work.
- Wildlife populations that continue to evolve outside the player's immediate view.
- Scalable simulation on a large, procedurally generated regional map.

### 1.1 Core Design Decisions

The following decisions are confirmed and form the baseline for implementation.

| Topic | Final decision |
|---|---|
| Individual identity | Every represented animal has its own persistent identity and individual data. |
| Off-screen reproduction | Wildlife can reproduce and change population outside the active camera area. |
| Domesticated identity | Domesticated animals remain individual entities with their own identity and attributes. |
| Wildlife threats | Eligible wild species can attack workers and domesticated animals under species- and situation-specific conditions. |
| Distant simulation | Population-level simulation is used for distant areas to control performance. |
| Initial player interaction | Hunting is the first player-facing animal interaction. |
| Future interactions | Taming, domestication, animal husbandry, products, and work are supported by the architecture. |

---

## 2. System Boundaries

The Animal System owns animal identity, species data, life cycle, animal needs, behavior, reproduction, population state, and animal-specific interactions.

It does not own general-purpose systems that already belong elsewhere:

- **World Geography** provides terrain, water, vegetation, climate, habitat suitability, and spatial queries.
- **Navigation** provides pathfinding and movement execution.
- **Resource Economy** receives hunting yields and animal products and records their ownership and transactions.
- **Society** provides worker identities and receives animal-related events that affect people.
- **Time System** provides simulation time, day, season, and elapsed-time information.
- **Construction** provides enclosures, barns, stables, and other animal facilities in later phases.

Use clear interfaces between systems. Avoid direct dependencies from individual animal scripts into unrelated economy, society, or world-generation implementation details.

---

## 3. Animal Categories

Species are grouped by broad ecological and gameplay roles. These categories provide defaults, not hard-coded behavior restrictions.

### 3.1 Herbivores

Examples:
- Deer
- Rabbit
- Wild sheep
- Wild goat

Typical traits:
- Feed on vegetation.
- Often flee from threats.
- May form herds or small groups.
- Some species may have domesticated counterparts or be eligible for domestication.

### 3.2 Omnivores

Examples:
- Wild boar
- Bear, depending on species definition

Typical traits:
- Use varied food sources.
- May be solitary or group-oriented.
- Can defend themselves or become aggressive under defined conditions.

### 3.3 Carnivores

Examples:
- Wolf
- Fox
- Bear

Typical traits:
- May hunt other animals.
- May defend territory or offspring.
- Can threaten workers or livestock.
- Pack behavior is optional and species-specific.

### 3.4 Domestic Species

Initial and future examples:
- Cow
- Sheep
- Goat
- Horse
- Chicken
- Pig
- Dog, if later included

Domestic species support ownership, care, controlled breeding, products, and work where appropriate.

---

## 4. Individual Animal Model

Each active animal is an individual entity with a stable unique identifier.

### 4.1 Identity

Recommended identity fields:

| Field | Description |
|---|---|
| `animal_id` | Persistent unique identifier |
| `species_id` | Reference to species definition |
| `sex` | Male or female |
| `birth_time` | Simulation time at birth |
| `age` | Derived or cached age |
| `life_stage` | Juvenile, adolescent, adult, senior |
| `parent_ids` | Optional parent identifiers |
| `group_id` | Optional herd or pack identifier |
| `owner_id` | Optional household, institution, or player owner |
| `name` | Optional display name, especially for domestic animals |

Identity must remain stable through saving, loading, movement between areas, domestication, and ownership changes.

### 4.2 Physical Attributes

Each animal has individual values, which may be influenced by species defaults, genetics, age, health, and condition.

- Health
- Strength
- Stamina
- Speed
- Defense
- Body condition
- Hunger
- Thirst
- Fatigue

Health and strength are separate attributes. A strong animal may be in poor health, and a healthy animal may have relatively low strength.

Use bounded values or clearly defined units. Do not mix normalized values and physical units without explicit conversion rules.

### 4.3 Behavioral Traits

Recommended traits:

- Aggression
- Fearfulness
- Curiosity
- Sociability
- Territorial tendency
- Human habituation
- Domestication potential

Traits influence behavior through species-specific profiles. They should not directly dictate every action; current needs, perception, health, and context also matter.

### 4.4 Genetics

Genetics are optional for the first playable animal prototype but should be supported by the data model.

Potential inherited attributes:
- Growth tendency
- Body size tendency
- Strength tendency
- Health resilience
- Temperament tendencies
- Product-related traits for domestic species

Offspring inherit configurable contributions from both parents with bounded variation. Skills and learned behavior are not copied as genetic attributes.

---

## 5. Species Definitions

Species-level information must be data-driven and stored in Godot `Resource` assets rather than embedded in behavior scripts.

A species definition should include:

- Species identifier and display name.
- Ecological category.
- Scene or visual resource.
- Default physical attribute ranges.
- Habitat preferences.
- Diet profile.
- Social structure.
- Activity pattern.
- Movement profile.
- Threat and defense profile.
- Reproduction profile.
- Life expectancy and life-stage thresholds.
- Domestication eligibility and profile.
- Hunting yield profile.
- Products and work capabilities, where relevant.

### 5.1 Example Species Resource

```gdscript
class_name AnimalSpeciesDefinition
extends Resource

enum SexMode {
    MALE_FEMALE
}

@export var species_id: StringName
@export var display_name: String
@export var category: StringName

@export var animal_scene: PackedScene

@export var sex_mode: SexMode = SexMode.MALE_FEMALE
@export var maturity_age_seasons: float    # 1 season = 1 year of age
@export var expected_lifespan_seasons: float

@export var habitat_profile: Resource
@export var diet_profile: Resource
@export var behavior_profile: Resource
@export var reproduction_profile: Resource
@export var domestication_profile: Resource
@export var product_profile: Resource
```

The example is a starting schema. Production code should use typed resources for each profile instead of an unstructured collection of generic resources.

---

## 6. Life Cycle and Age

Animals progress through configurable life stages.

Suggested generic stages:

1. Newborn
2. Juvenile
3. Adolescent
4. Adult
5. Senior
6. Dead

Species definitions determine the age thresholds. The same age boundaries must not be applied to every species.

Life stage affects:
- Movement and stamina.
- Feeding needs.
- Reproductive eligibility.
- Vulnerability and survival probability.
- Work eligibility for domestic animals.
- Product output where relevant.

Animals can die from natural causes, disease, environmental stress, predation, or player interaction. Death must be processed once and must release or update any relevant population, ownership, group, and resource records.

---

## 7. Reproduction System

Reproduction is a species-specific biological process involving eligible male and female animals.

### 7.1 Eligibility

A reproduction attempt may be considered only when:
- Both animals belong to compatible species.
- Their sexes are compatible.
- Both have reached the species-specific maturity threshold.
- Both are alive and in a suitable condition.
- The species is within its breeding period, if seasonal breeding applies.
- Environmental and population conditions permit reproduction.

Compatibility, breeding season, and other rules are configurable by species.

### 7.2 Reproduction Stages

```text
Eligible Adults
      |
      v
Breeding Eligibility Check
      |
      v
Mate Selection
      |
      v
Mating
      |
      v
Pregnancy / Gestation
      |
      v
Birth
      |
      v
New Individual Created
      |
      v
Growth and Life Stages
```

### 7.3 Reproduction Profile

Each species reproduction profile should define:

- Maturity age.
- Breeding season or year-round availability.
- Gestation duration.
- Typical litter size or offspring count.
- Minimum recovery interval between births, where applicable.
- Environmental modifiers.
- Condition and health modifiers.
- Optional social constraints.

All values must be species-configurable. Do not hard-code biological values in the reproduction manager.

### 7.4 Population Constraints

Reproduction must not create unlimited population growth.

Population change should be affected by:
- Habitat capacity.
- Food availability.
- Water availability.
- Seasonal conditions.
- Health and disease pressure.
- Predation.
- Natural mortality.
- Competition within the population.

The simulation should avoid abrupt population collapse or explosive growth caused by a single update. Use bounded rates, elapsed-time calculations, and validation tests.

---

## 8. Health, Condition, and Natural Mortality

The health model should be simpler than the human Society health model but sufficiently expressive for animal survival and gameplay.

Health and body condition may be influenced by:
- Age and life stage.
- Food and water availability.
- Environmental conditions.
- Disease.
- Injury.
- Fatigue and stress.
- Species-specific resilience.

The system should distinguish:
- **Health:** current biological condition.
- **Strength:** physical capability.
- **Stamina:** ability to sustain activity.
- **Body condition:** longer-term nutritional and physical state.

Possible mortality causes include:
- Natural aging.
- Disease.
- Environmental stress.
- Food or water scarcity.
- Predation.
- Hunting or other player interaction.

For simulation scalability, distant mortality may be calculated statistically, while nearby animal outcomes are resolved individually.

---

## 9. Needs and Feeding

Each species has a diet profile describing acceptable food categories and preferred habitat resources.

Potential needs:
- Food
- Water
- Rest
- Suitable environmental conditions
- Social contact, for social species

Wild animals obtain food from the environment. Domestic animals may consume resources supplied by their owner or graze in suitable areas.

The Animal System should query World Geography for vegetation and water availability. It should not maintain a duplicate copy of terrain or vegetation inventories.

Food consumption must be reflected in the relevant environmental or economic resource model. Avoid creating food from nothing or counting the same resource as consumed more than once.

---

## 10. Animal Behavior and AI

Use a state-based behavior architecture with species-specific decision profiles.

### 10.1 General Behavior States

| State | Purpose |
|---|---|
| Idle | No immediate action |
| Wandering | Local movement |
| SearchingFood | Finding an acceptable food source |
| Eating | Consuming food |
| Drinking | Consuming water |
| Resting | Recovering |
| Sleeping | Rest period |
| Socializing | Social interaction |
| SeekingMate | Reproduction-related behavior |
| Fleeing | Moving away from a perceived threat |
| Defending | Defensive response |
| Attacking | Species- and context-specific hostile response |
| Injured | Reduced-capability behavior |
| Dead | Terminal state |

Not every species needs every state. Species profiles define supported states and transition rules.

### 10.2 State Transitions

Transitions should consider:
- Current state.
- Perceived entities and threats.
- Needs and condition.
- Species behavior profile.
- Group context.
- Environment and navigation availability.

Avoid running expensive decision logic every rendered frame. Use scheduled decision intervals and event-driven updates where possible.

### 10.3 Group Behavior

Some species form herds, packs, or other social groups.

A group may contain:
- `group_id`
- Species identifier
- Member animal IDs
- Optional leader ID
- Current group state
- Group target or destination
- Group movement parameters

Group membership must not erase individual animal identity. Each member retains its own age, sex, health, attributes, and life history.

Group behavior is optional and species-specific. Solitary species should not be forced into groups.

---

## 11. Threats, Defense, and Attacks

Eligible wild species may respond aggressively to particular situations. They may also threaten domestic animals and workers.

Potential triggers include:
- Immediate perceived threat.
- Defensive response around offspring.
- Territorial behavior.
- Species-specific aggression.
- High stress or constrained escape options.

Each species uses a configurable threat profile:

```gdscript
class_name AnimalThreatProfile
extends Resource

@export var aggression: float
@export var fear_threshold: float
@export var detection_range: float
@export var retreat_threshold: float
@export var can_defend: bool
@export var can_attack_workers: bool
@export var can_attack_livestock: bool
```

The profile is a gameplay abstraction. It should not be treated as a realistic animal-handling guide.

### 11.1 Interaction Outcomes

The game simulation may resolve:
- Threat detected.
- Worker or animal alerted.
- Target attempts to leave the danger area.
- Animal retreats, defends, or attacks according to its profile.
- Health and condition are updated through the shared health interface.
- A threat or injury event is emitted for other systems.

Keep combat resolution separate from perception and decision-making. This allows different species to use different behaviors without duplicating the general interaction pipeline.

---

## 12. Hunting — Initial Player Interaction

Hunting is the first player-facing animal interaction in the initial release.

The hunting system should:
- Identify a valid target animal.
- Check whether the target is available and alive.
- Resolve the hunting interaction through the game's general interaction rules.
- Process the animal's death or escape outcome.
- Generate only the products defined by its species and condition.
- Transfer resulting resources to the correct owner or inventory.
- Record resource creation and transfer in the Resource Economy ledger.
- Update population and group membership.

Hunting yields must be data-driven. A species may provide meat, hide, or other defined resources, with quantities influenced by species, age, and condition where appropriate.

Do not directly add resources to a global inventory. Use the existing ownership, custody, and transaction rules from the Resource Economy system.

---

## 13. Taming and Domestication

Domestication is a future gameplay phase, but the architecture must support it from the beginning.

Not all species are eligible. Eligibility and domestication behavior are defined in the species resource.

Suggested progression:

1. **Wild:** Fully wild animal.
2. **Habituated:** Less reactive to repeated non-threatening human presence.
3. **Tamed:** Accepts a defined set of human interactions.
4. **Domesticated:** Recognized as a managed domestic animal.
5. **Managed:** Assigned to a household, facility, or work role where supported.

This progression is a game system, not a claim that every wild species can be domesticated.

### 13.1 Domestication Factors

Possible factors:
- Species eligibility.
- Individual temperament.
- Age and life stage.
- Health and condition.
- Human habituation.
- Consistency of care.
- Suitable housing and environment.

### 13.2 Ownership

Domesticated animals have explicit ownership data.

Ownership may refer to:
- A household.
- A public institution.
- A player-controlled organization.

Ownership and physical custody must remain separate, following the project's existing economy model. A worker may care for or transport an animal without becoming its owner.

Ownership changes must be recorded as real transfers. They must not duplicate animals or create duplicate assets.

---

## 14. Domestic Animal Economy

Domestic animals can eventually provide products and labor.

### 14.1 Products

Potential products:
- Meat
- Milk
- Eggs
- Wool
- Hide
- Other species-specific outputs

### 14.2 Work

Potential uses:
- Pulling carts.
- Carrying loads.
- Plowing fields.
- Riding or transport.

Only species with an appropriate capability may perform a work role. Work eligibility may depend on age, health, condition, training, and equipment.

### 14.3 Animal Care

Future animal husbandry may require:
- Food and water.
- Suitable shelter.
- Space and enclosure capacity.
- Health monitoring.
- Rest.
- Breeding management.

Animal products and work must integrate with Resource Economy and the relevant production systems. Product output must be recorded as a production event, with clear ownership and input costs.

---

## 15. Habitat and Geography Integration

Animal distribution is driven by habitat suitability rather than arbitrary random placement.

The Animal System queries World Geography for:
- Terrain type.
- Elevation and slope.
- Vegetation density and type.
- Water availability.
- Climate and season.
- Habitat capacity.
- Human settlement influence.

Example habitat preferences:

| Species | Typical habitat preference |
|---|---|
| Deer | Forest edges and grassland |
| Wild boar | Woodland and moist areas |
| Wolf | Forest and broad natural territories |
| Rabbit | Grassland and light woodland |
| Mountain goat | Rocky and mountainous terrain |
| Bear | Large forest and mountain habitats |

These are initial game-design associations and must be configurable. Species distribution should also account for suitable food, water, climate, and available habitat area.

### 15.1 Habitat Capacity

Each habitat region should expose an estimated capacity or suitability value for relevant species.

Population simulation uses this information to estimate:
- Suitable population range.
- Food competition.
- Reproduction modifiers.
- Migration or dispersal pressure.
- Long-term population stability.

The geography system remains the source of terrain and environmental data. The Animal System owns animal population data.

---

## 16. Population Simulation and Performance

The map is large (initially 512 × 512 logical cells), so the system must not instantiate a fully active 3D scene and AI controller for every animal across the entire region.

Use two simulation levels.

### 16.1 Active Individual Simulation

Animals in the active gameplay area are represented as individual entities with:
- Persistent identity.
- 3D scene and animation.
- Movement and navigation.
- Perception and behavior.
- Needs and condition updates.
- Individual interactions.

### 16.2 Background Population Simulation

Distant areas use population-level simulation.

A population record may track:
- Species.
- Estimated number of males and females.
- Age distribution.
- Population condition.
- Habitat region.
- Reproduction and mortality estimates.
- Last simulation timestamp.
- Random state or deterministic simulation seed.

The background model must preserve continuity. When an area becomes active, it should create individual animal entities from the population state. When an area becomes inactive, eligible individuals may be aggregated back into population records.

### 16.3 Promotion and Demotion

**Promotion:** Convert part of a background population into individual animal entities when the area becomes active.

**Demotion:** Aggregate eligible distant individuals into population records when the area is no longer actively simulated.

Promotion and demotion must preserve population totals and relevant demographic information. Do not duplicate or silently delete animals during conversion.

### 16.4 Simulation Scheduling

- Use simulation ticks rather than per-frame updates for biological processes.
- Use lower update frequency for distant populations.
- Use event-driven updates for important changes.
- Avoid simulating every animal's full behavior when it is outside the active area.
- Keep the simulation compatible with pause and 1×, 2×, and 3× game speeds.

---

## 17. Save and Load

The save system must preserve both individual animals and background populations.

Suggested save data:

```text
AnimalSave/
├── animal_system_metadata
├── population_regions/
│   ├── region_000
│   └── region_001
├── active_animals/
│   ├── animal_000001
│   └── animal_000002
├── groups/
├── pregnancies/
├── ownership_records/
└── world_interaction_state/
```

Save fields should include:
- Animal system schema version.
- Species database version or stable species identifiers.
- Individual animal data.
- Group membership.
- Pregnancy state and expected birth time.
- Ownership records.
- Background population data.
- Last simulation timestamps.
- Relevant random generator state.

Use stable identifiers and versioned serialization. A save/load cycle must not duplicate births, repeat resource yields, or reset population changes.

---

## 18. Godot Project Structure

Recommended directory structure:

```text
Animals/
├── AnimalManager.gd
├── AnimalDatabase.gd
├── AnimalRegistry.gd
│
├── Core/
│   ├── AnimalData.gd
│   ├── AnimalIdentity.gd
│   ├── AnimalStats.gd
│   ├── AnimalState.gd
│   └── AnimalLifeCycle.gd
│
├── Species/
│   ├── AnimalSpeciesDefinition.gd
│   ├── SpeciesRegistry.gd
│   └── Profiles/
│       ├── AnimalHabitatProfile.gd
│       ├── AnimalDietProfile.gd
│       ├── AnimalBehaviorProfile.gd
│       ├── AnimalReproductionProfile.gd
│       ├── AnimalThreatProfile.gd
│       └── AnimalDomesticationProfile.gd
│
├── Genetics/
│   ├── AnimalGenetics.gd
│   └── AnimalInheritanceManager.gd
│
├── Population/
│   ├── AnimalPopulationManager.gd
│   ├── AnimalPopulationData.gd
│   ├── PopulationSimulator.gd
│   ├── AnimalHerdManager.gd
│   └── AnimalActivationManager.gd
│
├── Reproduction/
│   ├── AnimalBreedingManager.gd
│   ├── PregnancyManager.gd
│   └── AnimalBirthManager.gd
│
├── AI/
│   ├── AnimalAIController.gd
│   ├── AnimalStateMachine.gd
│   ├── AnimalPerception.gd
│   └── AnimalBehavior.gd
│
├── Needs/
│   ├── AnimalNeedsComponent.gd
│   └── AnimalFeedingManager.gd
│
├── Health/
│   ├── AnimalHealthManager.gd
│   └── AnimalCondition.gd
│
├── Domestication/
│   ├── DomesticationManager.gd
│   ├── TamingManager.gd
│   └── AnimalOwnershipManager.gd
│
├── Interaction/
│   ├── HuntingManager.gd
│   ├── AnimalInteraction.gd
│   └── AnimalThreatManager.gd
│
├── Economy/
│   ├── AnimalProductManager.gd
│   └── AnimalWorkManager.gd
│
├── Rendering/
│   ├── AnimalRenderer.gd
│   └── AnimalLODManager.gd
│
├── Scenes/
│   ├── Animal.tscn
│   └── Species/
│
└── Resources/
    ├── Species/
    ├── Habitats/
    ├── Diets/
    ├── Behaviors/
    ├── Reproduction/
    ├── Domestication/
    └── Products/
```

This structure is a logical organization. It does not require every script to become a separate autoload singleton. Use scene-local components and manager services according to ownership and lifetime.

---

## 19. Animal Scene Architecture

A generic active animal scene may use the following structure:

```text
Animal.tscn
└── AnimalRoot (CharacterBody3D or suitable movement root)
    ├── VisualRoot
    │   ├── Model
    │   ├── AnimationPlayer
    │   └── AnimationTree
    ├── CollisionShape3D
    ├── NavigationAgent3D
    ├── DetectionArea
    │   └── CollisionShape3D
    └── Components
        ├── NeedsComponent
        ├── HealthComponent
        ├── MovementComponent
        └── BehaviorComponent
```

Choose the movement root based on the actual movement implementation. Do not use a physics body merely as a container if its physics behavior is not needed.

The visual model, animation, collision, and species data should be replaceable without rewriting the animal's core identity and life-cycle logic.

---

## 20. Main Class Responsibilities

| Class | Responsibility |
|---|---|
| `AnimalManager` | Coordinates the animal domain and exposes high-level operations |
| `AnimalRegistry` | Resolves stable animal IDs to active or persisted records |
| `AnimalDatabase` | Provides species definitions |
| `AnimalPopulationManager` | Owns regional population records |
| `PopulationSimulator` | Advances distant population state |
| `AnimalActivationManager` | Promotes and demotes individuals between simulation levels |
| `AnimalBreedingManager` | Finds and validates breeding opportunities |
| `PregnancyManager` | Tracks gestation state |
| `AnimalBirthManager` | Creates offspring and records parent relationships |
| `AnimalAIController` | Coordinates active animal decisions |
| `AnimalStateMachine` | Manages behavior state transitions |
| `AnimalHealthManager` | Applies health and condition changes |
| `HuntingManager` | Resolves hunting interactions and yields |
| `DomesticationManager` | Coordinates taming and domestication progression |
| `AnimalOwnershipManager` | Tracks ownership transfers |
| `AnimalProductManager` | Integrates animal products with the economy |
| `AnimalWorkManager` | Exposes eligible animal labor capabilities |

Managers should have clear responsibilities and should not become monolithic classes.

---

## 21. Events and System Integration

Use signals or a project-level event mechanism for cross-system communication.

Suggested events:

```text
animal_spawned(animal_id)
animal_activated(animal_id)
animal_deactivated(animal_id)
animal_state_changed(animal_id, old_state, new_state)
animal_health_changed(animal_id)
animal_injured(animal_id)
animal_died(animal_id, cause)
animal_bred(parent_a_id, parent_b_id)
animal_pregnancy_started(animal_id)
animal_born(animal_id, parent_ids)
animal_group_changed(animal_id, group_id)
animal_hunted(animal_id, hunter_id)
animal_taming_progress_changed(animal_id)
animal_domesticated(animal_id, owner_id)
animal_owner_changed(animal_id, old_owner_id, new_owner_id)
animal_product_generated(animal_id, product_id, quantity)
```

Events should carry stable identifiers and minimal data. Systems that need more information should query the owning manager rather than duplicating entire animal records in event payloads.

### 21.1 Economy Integration

- Hunting yields are submitted to Resource Economy.
- Domestic products are recorded as production events.
- Ownership and custody remain distinct.
- Animal ownership transfers must be ledgered where required.
- Animal death must not automatically create products unless a defined game rule explicitly requires it.

### 21.2 Society Integration

- Workers can perceive and respond to animal threats.
- Worker injuries or other outcomes are passed to Society through its supported interfaces.
- Animal ownership may belong to a household.
- Care and work assignments may be performed by workers without changing animal ownership.

### 21.3 World Integration

- Habitat queries use World Geography.
- Animal movement uses Navigation.
- Water and vegetation availability come from their owning world systems.
- Seasonal and climate state comes from the Time and Climate systems.

---

## 22. Initial Species Roster

The initial roster should be small enough to build and test thoroughly.

Suggested wildlife:
- Deer
- Rabbit
- Wild boar
- Wolf

Suggested later wildlife:
- Fox
- Bear
- Mountain goat

Suggested domestic species for later phases:
- Cow
- Sheep
- Goat
- Horse
- Chicken
- Pig

The roster is a design proposal. Each species should be added only when its model, animation, habitat, behavior, and gameplay role are ready.

---

## 23. Implementation Roadmap

### Phase 1 — Animal MVP

Goal: establish individual wildlife and the first player interaction.

Implement:
- Species definitions.
- Stable animal identity.
- Male/female sex.
- Age and life stage.
- Individual health and strength.
- Basic movement and needs.
- Habitat-based spawning.
- Basic behavior states.
- Hunting interaction.
- Hunting yield integration.
- Save/load for individual animals.

Initial test species: deer and wild boar, followed by rabbit and wolf when their behavior profiles are ready.

### Phase 2 — Ecology and Reproduction

Implement:
- Maturity and life stages.
- Mate eligibility.
- Breeding seasons.
- Pregnancy and birth.
- Parent relationships.
- Offspring creation.
- Natural mortality.
- Habitat capacity.
- Off-screen population simulation.

### Phase 3 — Advanced Behavior

Implement:
- Herd and pack membership.
- Group movement.
- Threat perception.
- Fleeing and defensive behavior.
- Species-specific hostile responses.
- Worker and livestock threat events.
- Population response to predation and environmental pressure.

### Phase 4 — Domestication and Husbandry

Implement:
- Domestication eligibility.
- Habituation and taming progression.
- Individual domestic animal records.
- Ownership and custody.
- Enclosures and facilities.
- Feeding and care.
- Controlled breeding.
- Products and animal work.

### Phase 5 — Optimization and Polish

Implement:
- Active/background simulation transitions.
- Animal LOD and rendering optimization.
- Population simulation profiling.
- Large-map stress tests.
- Save compatibility and migration.
- UI for animal inspection and management.

---

## 24. Acceptance Criteria and Tests

### Identity and Attributes
- Every active animal has a unique stable ID.
- Two animals of the same species can have different attributes.
- Sex, age, health, strength, and life stage persist after save/load.
- Domestication does not replace or reset individual identity.

### Reproduction
- Only compatible eligible animals can reproduce.
- Offspring receive new unique IDs.
- Parent IDs are recorded correctly.
- Gestation does not complete more than once after save/load.
- Population growth is bounded by habitat and survival conditions.

### Background Simulation
- Distant populations continue to change over elapsed simulation time.
- Promotion does not duplicate animals.
- Demotion does not lose population records.
- Active and background population totals reconcile within defined simulation rules.

### Behavior and Threats
- Species use only supported behavior states.
- Threat responses depend on species profiles and context.
- Eligible wildlife can create threat events for workers and livestock.
- Threat and health systems do not update the same outcome twice.

### Hunting and Economy
- A hunted animal is processed exactly once.
- Yields match the species profile and condition rules.
- Resources are transferred through Resource Economy.
- Ownership and custody are not conflated.

### Domestication
- Ineligible species cannot be domesticated.
- Domestication progression is persistent.
- Domestic animals retain individual identities.
- Ownership transfers do not duplicate animals.

### Performance
- Distant populations do not require one active 3D scene per animal.
- Active animal AI does not run expensive decisions every frame.
- Large-map tests meet the project's target frame time and memory budget.

---

## 25. Technical Invariants

The following rules must always hold:

1. An animal ID identifies exactly one animal record.
2. An animal cannot be both alive and dead.
3. A birth event creates exactly one offspring record per offspring.
4. A pregnancy cannot produce duplicate birth events.
5. An animal belongs to at most one active group at a time, unless a future group model explicitly supports otherwise.
6. Individual identity is preserved across active/background simulation transitions.
7. Population totals are reconciled during promotion and demotion.
8. An animal has at most one current owner, unless shared ownership is explicitly implemented.
9. Ownership and custody are separate concepts.
10. Hunting yields and domestic products are recorded through Resource Economy.
11. The Animal System does not own or duplicate terrain, water, vegetation, or climate data.
12. All biological time calculations use the game's simulation clock and respect pause and time-scale settings.

---

## 26. Recommended First Implementation

Begin with a small, complete vertical slice rather than implementing every planned subsystem at once.

Recommended order:

1. `AnimalSpeciesDefinition`
2. `AnimalData`
3. `AnimalRegistry`
4. `AnimalManager`
5. Basic `Animal.tscn`
6. Habitat-based spawning
7. Individual movement and a small state machine
8. Animal inspection UI
9. Hunting interaction
10. Economy yield integration
11. Save/load tests

Once this vertical slice is stable, add reproduction and background population simulation before expanding the species roster.

---

## 27. Final Architecture Summary

Medieval Dominion's Animal System is an individual-entity and population simulation system.

Its defining principles are:

- Individual animals have persistent identities and distinct attributes.
- Male and female animals reproduce according to species-specific biological profiles.
- Wildlife populations evolve both inside and outside the active view.
- Distant populations use efficient statistical simulation.
- Domesticated animals remain individually identifiable.
- Wildlife may threaten workers and livestock through configurable species behavior.
- Hunting is the initial player interaction.
- Domestication, husbandry, products, and animal labor are future gameplay layers.
- Geography, Navigation, Society, Time, and Resource Economy remain separate systems connected through explicit interfaces.

This architecture supports a living regional ecosystem while keeping the first implementation achievable and the simulation scalable.