# Medieval Dominion — Challenge System Design

**Document Type:** Technical Design Specification  
**Project:** Medieval Dominion  
**Engine:** Godot 4.x  
**Implementation Language:** GDScript  
**Architecture:** Modular, Data-Driven, Event-Driven  
**Status:** Design Finalized

---

## 1. Final Design Decisions

The following decisions define the foundation of the Challenge System.

| Design Area | Final Decision |
|---|---|
| Game Model | Sandbox |
| Event Model | Hybrid: Simulation Events + Random Events |
| Failure Model | Configurable |
| Engine | Godot 4.x |
| Implementation Language | GDScript |
| Architecture | Modular, Data-Driven, Event-Driven |

These decisions establish three central principles:

1. The game must not force the player to follow a predefined progression path.
2. Challenges should primarily emerge from the actual state and simulation of the world.
3. The player must be able to configure which conditions can cause a game-over state.

The Challenge System is responsible for detecting, organizing, tracking, presenting, and coordinating challenges. It does not own the simulation logic of the economy, society, climate, geography, animals, production, or military systems. Each domain system remains responsible for its own rules and state.

## 2. Design Philosophy

### 2.1. Sandbox Without Mandatory Objectives

In Sandbox mode:

- There are no mandatory story missions or fixed campaign objectives.
- The player chooses their own development goals and play style.
- Settlement, economy, population, territory, and military development are player-directed.
- Events emerge from world conditions and configured event rules.
- Optional goals and milestones may be provided, but they must not block continued play.
- The world may continue indefinitely unless the selected failure configuration activates a game-over condition.

### 2.2. Challenges Emerge from Simulation

Challenges should not be created exclusively by a random event generator.

Examples:

- Food shortages should emerge from an imbalance between production, storage, trade, and consumption.
- Labor shortages should reflect population, age, employment, household needs, and available jobs.
- Wildlife population decline should reflect hunting, reproduction, disease, predators, and habitat capacity.
- Low satisfaction should reflect actual living conditions and household circumstances.
- Military threats should reflect neighboring realms, territorial conditions, diplomacy, and security.

The primary source of challenges is therefore the simulated state of the world.

## 3. Challenge Categories

The game uses eight official challenge categories.

| Category | Related Systems | Example Challenges |
|---|---|---|
| Environmental | Climate, Geography | Drought, severe winter, flooding |
| Economic | Economy, Market | Cash-flow crisis, production shortage |
| Social | Society, Population | Dissatisfaction, housing shortage |
| Ecological | Animals, Environment | Wildlife decline, livestock disease |
| Military & Security | Military, Diplomacy | Border threat, unsafe trade routes |
| Production & Infrastructure | Production, Construction | Building deterioration, tool shortage |
| Political | Diplomacy, Government | Border disputes, tax pressure |
| Expansion | World, Settlement | Land shortage, expansion costs |

A challenge may affect multiple categories or systems.

For example, a drought may be classified primarily as an environmental challenge while also producing economic, social, and ecological consequences. It should remain one originating event with linked effects, rather than being incorrectly registered as several unrelated events.

## 4. Hybrid Event System

The event architecture consists of two independent but coordinated sources.

### 4.1. Simulation Events

Simulation events are generated from actual world conditions.

Example:

```text
Food Consumption > Food Production
              |
              v
       Food Stock Declines
              |
              v
       Critical Food Level
              |
              v
       Food Shortage Challenge
```

Simulation events should be evaluated at appropriate simulation intervals or in response to relevant state changes. They should not require continuous per-frame evaluation.

### 4.2. Random Events

Random events introduce uncertainty, opportunities, and additional pressure. They must still obey world-context requirements.

Examples:

- Flooding may occur only in geographically suitable areas.
- A mineral discovery may occur only where a valid deposit exists.
- A trading caravan may arrive only where a valid trade route and destination exist.
- Livestock disease events should consider animal populations and relevant ecological conditions.
- Political events should require relevant realms, relationships, or territorial conditions.

Randomness must not mean lack of logic.

### 4.3. Event Validation and Coordination

Before an event is activated, the system should validate:

- Eligibility conditions
- Region restrictions
- Required entities and resources
- Event cooldowns
- Conflicts with other active events
- Maximum concurrent event limits
- Duplicate-event prevention rules

Each event definition should support:

- `cooldown_duration`
- `probability_weight`
- `eligibility_conditions`
- `region_restrictions`
- `conflict_rules`
- `maximum_concurrent_instances`

Similar events should not repeatedly occur in the same region without a valid reason.

## 5. Challenge Data Model

Each active challenge is represented by an independent `ChallengeInstance`.

```text
ChallengeInstance
|
+-- Identity
|   +-- Challenge ID
|   +-- Challenge Definition ID
|   +-- Source Event ID
|
+-- Classification
|   +-- Category
|   +-- Severity
|   +-- Priority
|
+-- Context
|   +-- Region ID
|   +-- Affected Entities
|   +-- Related Systems
|
+-- Lifecycle
|   +-- Created At
|   +-- Activated At
|   +-- Current Status
|   +-- Resolved At
|
+-- Impact
|   +-- Current Impact
|   +-- Potential Impact
|   +-- Recovery Conditions
|
+-- Resolution
    +-- Available Responses
    +-- Selected Response
    +-- Final Outcome
```

### 5.1. Challenge Lifecycle

| Status | Description |
|---|---|
| Detected | Conditions indicating a challenge have been identified. |
| Pending | The challenge is awaiting validation or activation. |
| Active | The challenge is currently active. |
| Escalating | Its severity or impact is increasing. |
| Stabilizing | Conditions are improving but the challenge is not yet resolved. |
| Resolved | The challenge's resolution conditions have been met. |
| Failed | A configured failure condition has been triggered. |
| Archived | The completed challenge has been moved to historical records. |

A challenge does not have to pass through every status.

## 6. Challenge Severity System

Severity should represent the actual impact of a challenge.

| Severity | Meaning | Example |
|---|---|---|
| Minor | Limited impact | Small production decrease |
| Moderate | Requires attention | Declining food reserves |
| Major | Requires significant action | Housing crisis |
| Critical | Serious threat to stability | Widespread food shortage |
| Catastrophic | Threatens the survival of the realm | Severe multi-system crisis |

Severity should not be determined by a single fixed value.

A conceptual model is:

\[
Severity = f(Impact,\ Duration,\ Scope,\ RecoveryCost)
\]

Where:

- `Impact`: Magnitude of the current effect.
- `Duration`: How long the condition has persisted.
- `Scope`: Number of people, buildings, or regions affected.
- `RecoveryCost`: Estimated effort and resources required for recovery.

The exact evaluation rules should be configurable by challenge type.

### 6.1. Dynamic Severity

Severity may increase or decrease as world conditions change.

For example, a food shortage may progress from Minor to Moderate, Major, and Critical as reserves decline and more households are affected. If production recovers or trade restores supplies, severity should decrease.

Severity evaluation should be based on measurable domain data, not arbitrary escalation.

## 7. Dynamic Challenges and Dependency Chains

Challenges may influence other challenges.

A challenge may:

- Create a new challenge.
- Increase the severity of another challenge.
- Reduce the severity of another challenge.
- Contribute to the resolution of related challenges.

Example:

```text
Reduced Agricultural Production
              |
              v
       Declining Food Reserves
              |
              v
       Household Economic Pressure
              |
              v
       Lower Satisfaction and Productivity
              |
              v
          Labor Shortage
```

### 7.1. Dependency Rules

To prevent infinite loops and repeated effects:

- Each challenge should record its parent and related challenge identifiers where applicable.
- Challenge chains must have a configurable maximum depth.
- Every generated effect must have a unique source and effect identifier.
- The same effect must not be applied more than once for the same simulation period.
- Dependency cycles must be detected and controlled.
- A challenge must not repeatedly recreate its own cause without a valid new state transition.

The dependency system should coordinate consequences without replacing the simulation logic of the affected domain systems.

## 8. Player Responses and Resolution System

Players should have meaningful ways to respond to challenges. Not every challenge needs a modal window or a fixed set of choices.

Three response models are supported.

### 8.1. Direct Management

The player resolves a challenge through normal gameplay and management.

Examples:

- Increase food production.
- Build additional storage.
- Assign available workers.
- Repair damaged buildings.
- Manage livestock and wildlife populations.

### 8.2. Strategic Decisions

Some challenges offer explicit decisions with different costs and consequences.

Example: Food Shortage

| Response | Potential Consequence |
|---|---|
| Import food | Higher financial cost, faster supply recovery |
| Reduce exports | Preserves domestic reserves |
| Expand agriculture | High initial cost, potential long-term benefit |
| Introduce rationing | Reduces consumption but may lower satisfaction |
| Attract additional workers | Increases labor capacity and food demand |

These outcomes are illustrative. Actual effects must be calculated by the relevant economy, society, and production systems.

### 8.3. Automatic Resolution

Some challenges may resolve through simulation without direct player intervention.

Examples:

- Weather conditions improve.
- Wildlife populations recover naturally.
- Damage effects decline after the triggering event ends.
- Production resumes after infrastructure repairs are completed.

The system should not force the player to manually acknowledge or resolve every minor issue.

## 9. Configurable Failure System

The player can configure what failure means when creating a new world.

Failure configuration is separate from general difficulty settings.

### 9.1. Failure Types

#### Survival Failure

The game may end if the settlement or realm loses the conditions required for continued survival.

Example: essential living conditions can no longer be maintained and no viable recovery path remains.

#### Economic Failure

The game may end if the realm remains economically unsustainable for a configured period.

Example: persistent, unmanageable liabilities combined with insufficient resources to continue essential operations.

#### Military Failure

The game may end if the player loses the conditions defined as essential for maintaining their realm.

The exact conditions should be configurable and should not assume that every military defeat means the end of the game.

#### Social Failure

The game may end if the social structure collapses or the settlement loses the population conditions required for continued operation.

#### No Game Over

None of the configured failure categories ends the game. The world continues to simulate, and the player may attempt recovery.

### 9.2. Failure Configuration

Each failure category should be independently configurable.

Suggested default preset:

| Failure Type | Suggested Default |
|---|---|
| Survival | Enabled |
| Economic | Disabled |
| Military | Disabled |
| Social | Disabled |
| No Game Over | Disabled |

These are suggested defaults, not mandatory restrictions. Players should be able to change them.

### 9.3. Failure Conditions

Each failure rule should define:

- `failure_threshold`: The condition that activates the failure evaluation.
- `grace_period`: How long the condition must persist.
- `recovery_condition`: The condition that cancels or reverses the failure state.

A temporary decline in food reserves must not immediately cause a game over. Failure should require a persistent condition and a fair opportunity for recovery.

**Core rule:** Failure must be the result of sustained, observable world conditions rather than an arbitrary one-time event.

## 10. Difficulty Profiles

General difficulty settings should be independent of failure configuration.

A `DifficultyProfile` should expose configurable parameters such as:

| Setting | Effect |
|---|---|
| Environmental Pressure | Intensity of environmental challenges |
| Resource Availability | Abundance of natural resources |
| Economic Pressure | Difficulty of economic management |
| Population Needs | Intensity of population needs |
| Animal Ecology | Difficulty of wildlife and livestock management |
| Political Pressure | Intensity of political challenges |
| Military Pressure | Intensity of military threats |
| Random Event Frequency | Frequency of eligible random events |
| Challenge Escalation | Rate at which challenge severity can increase |
| Recovery Rate | Rate at which conditions can recover |

These parameters should remain independent. For example, a player may choose abundant natural resources while retaining high economic and social pressure.

## 11. User Interface and Notifications

A `ChallengeDashboard` should allow players to understand the most important active challenges without constantly inspecting every management screen.

It should support:

- Displaying active challenges.
- Sorting by severity and priority.
- Showing the affected region.
- Showing affected systems and entities.
- Displaying challenge duration.
- Showing whether conditions are improving or worsening.
- Displaying relevant management suggestions.
- Opening challenge details.
- Accessing event and challenge history.

Important events should also use the game's notification system.

The dashboard must display data from actual challenge instances. It must not contain hardcoded challenge states or simulated example values in the production UI.

## 12. Godot 4 Technical Architecture

Suggested directory structure:

```text
Challenges/
|
+-- ChallengeManager.gd
+-- ChallengeDatabase.gd
+-- ChallengeEventBridge.gd
|
+-- Core/
|   +-- ChallengeDefinition.gd
|   +-- ChallengeInstance.gd
|   +-- ChallengeCategory.gd
|   +-- ChallengeSeverity.gd
|   +-- ChallengeStatus.gd
|   +-- ChallengeContext.gd
|
+-- Detection/
|   +-- ChallengeDetector.gd
|   +-- ConditionEvaluator.gd
|   +-- ThresholdMonitor.gd
|
+-- Events/
|   +-- EventManager.gd
|   +-- SimulationEventProcessor.gd
|   +-- RandomEventGenerator.gd
|   +-- EventDefinition.gd
|   +-- EventValidator.gd
|   +-- EventCooldownManager.gd
|
+-- Dynamic/
|   +-- DynamicChallengeManager.gd
|   +-- ChallengeDependency.gd
|   +-- ChallengeChainProcessor.gd
|   +-- DependencyValidator.gd
|
+-- Severity/
|   +-- SeverityEvaluator.gd
|   +-- ImpactCalculator.gd
|
+-- Resolution/
|   +-- ChallengeResolutionManager.gd
|   +-- ResolutionOption.gd
|   +-- RecoveryMonitor.gd
|
+-- Failure/
|   +-- FailureManager.gd
|   +-- FailureCondition.gd
|   +-- FailureEvaluator.gd
|   +-- FailureConfiguration.gd
|
+-- Difficulty/
|   +-- DifficultyManager.gd
|   +-- DifficultyProfile.gd
|
+-- UI/
|   +-- ChallengeDashboard.gd
|   +-- ChallengeNotification.gd
|   +-- ChallengeDetailsPanel.gd
|   +-- EventHistoryPanel.gd
|
+-- Save/
|   +-- ChallengeSaveData.gd
|   +-- ChallengeSerializer.gd
|
+-- Resources/
    +-- ChallengeDefinitions/
    +-- EventDefinitions/
    +-- DifficultyProfiles/
    +-- FailureProfiles/
```

### 12.1. ChallengeManager Responsibilities

`ChallengeManager` is the central coordinator. Its responsibilities include:

1. Receiving events from other game systems.
2. Coordinating challenge detection.
3. Creating and registering challenge instances.
4. Updating challenge lifecycle states.
5. Coordinating severity evaluation.
6. Managing challenge dependencies.
7. Sending notifications.
8. Coordinating with the Failure Manager.
9. Coordinating challenge save and load operations.

It must not contain every rule and calculation. Specialized responsibilities belong to their respective modules.

### 12.2. Communication with Other Systems

```text
Climate System ---------+
Economy System ---------+
Society System ---------+
Animal System ----------+
Military System --------+--> ChallengeEventBridge
Construction System ----+             |
Geography System -------+             v
Production System ------+       ChallengeManager
                                      |
                       +--------------+--------------+
                       |              |              |
                       v              v              v
                   Detection      Resolution       Failure
                       |              |              |
                       +--------------+--------------+
                                      |
                                      v
                                   UI / Save
```

The `ChallengeEventBridge` should translate domain events into a stable format that the Challenge System can understand. It should not expose or modify another system's internal data.

### 12.3. Data-Driven Definitions

Challenge definitions should use Godot `Resource` files. Adding a new challenge should not require rewriting the core manager.

Conceptual GDScript example:

```gdscript
class_name ChallengeDefinition
extends Resource

@export var challenge_id: StringName
@export var display_name: String
@export var category: int

@export var detection_conditions: Array[Resource]
@export var severity_rules: Array[Resource]

@export var minimum_duration: float
@export var cooldown_duration: float

@export var affected_systems: Array[StringName]
@export var resolution_options: Array[Resource]
```

This is an initial data contract. The final condition, severity, and resolution Resource types should be defined during implementation.

## 13. Scheduling and Performance

Medieval Dominion uses a large regional procedural world with many independent people and animals. Challenge evaluation must not run continuously for every challenge on every rendered frame.

Suggested evaluation strategy:

| Operation | Suggested Evaluation Timing |
|---|---|
| Important immediate changes | Event-driven |
| Resources and stockpiles | Every configured number of in-game hours |
| Social needs | Daily |
| Production and consumption | Daily |
| Animal conditions | According to the animal simulation schedule |
| Climate changes | Daily and seasonal |
| Challenge severity | After relevant changes or periodically |
| Random events | At configured eligible evaluation points |
| Failure conditions | On relevant state changes and scheduled checks |

These intervals are initial design values and should be tuned through profiling and simulation tests.

All challenge timing must use the game's simulation clock. Pause and the 1x, 2x, and 3x time scales must be respected consistently. Real-world system time must not determine in-game challenge duration.

## 14. Save and Load

Challenge state must be saved as part of the world state.

Required saved information:

- Active challenge instances
- Archived challenges
- Event history
- Event cooldowns
- Random generator state
- Challenge dependencies
- Failure configuration
- Active failure conditions
- Difficulty profile
- Pending events

### 14.1. Data Invariants

The following rules must always hold:

1. Every challenge instance has a unique identifier.
2. One event must not be registered twice as the same occurrence.
3. An economic or simulation effect must not be applied twice.
4. A resolved challenge must not become active again unless a new valid occurrence creates a new instance.
5. Loading a save must not recreate already processed events.
6. Random generator state and seed information must be recoverable.
7. A challenge must not directly modify another system's private data.
8. Failure state after loading must be consistent with the saved world state.
9. Pending events must be processed exactly once according to their saved status.
10. Save schema versions must support controlled migration when the data model changes.

## 15. Implementation Roadmap

The Challenge System should be developed incrementally. Its core framework can be created early, while domain-specific integrations should be added as the corresponding game systems become available.

### Phase 1 — Core Challenge Framework

- Challenge Definition
- Challenge Instance
- Challenge Manager
- Challenge Status
- Challenge Categories
- Event Bridge

### Phase 2 — Simulation Detection

- Resource shortage detection
- Production problem detection
- Food crisis detection
- Population problem detection
- Challenge severity evaluation

### Phase 3 — Hybrid Event System

- Simulation Events
- Random Events
- Event Validation
- Cooldown Management
- Probability Management
- Duplicate and conflict prevention

### Phase 4 — Dynamic Challenges

- Dependency Graph
- Challenge Chains
- Escalation
- Stabilization
- Recovery

### Phase 5 — Resolution and Failure

- Resolution Options
- Automatic Recovery
- Failure Conditions
- Configurable Failure Modes
- Difficulty Profiles

### Phase 6 — UI and Notifications

- Challenge Dashboard
- Event Notifications
- Challenge Details
- Event History

### Phase 7 — Save, Load, and Optimization

- Serialization
- Deterministic Event Processing
- Performance Tests
- Integration Tests
- Long-running World Simulation Tests

## 16. Acceptance Criteria

The Challenge System is ready for production integration when:

- [ ] Sandbox gameplay can continue without mandatory missions.
- [ ] Simulation challenges emerge from actual world conditions.
- [ ] Random events occur only when their eligibility conditions are satisfied.
- [ ] Duplicate and conflicting events are controlled.
- [ ] Challenge severity changes according to world conditions.
- [ ] Challenge dependency chains cannot create infinite loops.
- [ ] Players have meaningful responses to important challenges.
- [ ] Some challenges can recover automatically through simulation.
- [ ] Failure categories can be configured independently.
- [ ] Players can continue playing with Game Over disabled.
- [ ] Pause and time scaling are respected.
- [ ] Save and load restore challenge state without duplicating effects.
- [ ] Performance remains acceptable on large maps and during long simulations.

## 17. Final Architecture Summary

The final Challenge System is based on the following decisions:

- **Sandbox:** The world has no mandatory progression path or compulsory story missions.
- **Hybrid Events:** Events combine simulation-derived conditions and context-valid random occurrences.
- **Configurable Failure:** Players control which failure conditions can end a game.
- **Dynamic Challenges:** Challenges can interact and create meaningful consequence chains.
- **Data-Driven Architecture:** New challenges and events can be added without rewriting the core system.
- **Domain Ownership:** Economy, society, animals, climate, military, and other systems remain responsible for their own simulation rules.
- **Simulation-Time Consistency:** Challenge timing follows the in-game clock and respects pause and time scaling.
- **Deterministic Persistence:** Save/load preserves event and challenge state without replaying processed effects.

### Recommended Development Order

Build the `Challenge Core`, `Event System`, and `Detection System` first. Then integrate the Challenge System with the economy, society, geography, animals, production, and military systems as those systems become available.

This makes the Challenge System part of the game's architecture from the beginning without creating runtime dependencies on systems that have not yet been implemented.
