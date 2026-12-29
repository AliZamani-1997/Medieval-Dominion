# Medieval Dominion -- Graphics Architecture

## Blender + Godot 4 \| Scalable Realistic Graphics

**Document type:** Technical architecture and production standard\
**Project:** Medieval Dominion\
**Engine:** Godot 4\
**3D content pipeline:** Blender → glTF 2.0 / GLB → Godot\
**Graphics targets:** Low, Medium, High, Ultra\
**Status:** Proposed baseline architecture

------------------------------------------------------------------------

## 1. Purpose and Scope

This document defines a scalable graphics architecture for Medieval
Dominion. The objective is to create a detailed, realistic medieval
strategy game while supporting a broad range of desktop hardware.

The architecture must support:

-   Large, procedurally generated regional maps.
-   An isometric 3D camera.
-   Medieval settlements, castles, farms, workshops, roads, forests,
    rivers, and mountains.
-   Individual civilian workers and animals.
-   Customizable soldiers whose equipment can be selected and changed.
-   Large military formations and battlefield effects.
-   Buildings and equipment with visual damage states.
-   Dynamic weather and seasonal presentation.
-   Configurable graphics quality without changing gameplay rules.

The graphics system must preserve the existing gameplay architecture.
Rendering optimizations must not silently change simulation behavior,
unit ownership, combat outcomes, economy, or other game rules.

## 2. Core Architecture Decisions

  Area                     Standard
  ------------------------ ----------------------------------------
  Game engine              Godot 4
  Asset authoring          Blender
  Interchange format       glTF 2.0 / GLB
  Primary renderer         GL Compatibility (validated baseline)
  Graphics presets         Low, Medium, High, Ultra
  Camera                   Existing isometric gameplay camera
  World                    Large procedural regional maps
  Material workflow        PBR
  Asset detail             LOD and distance-based visibility
  Dense repeated objects   MultiMesh where appropriate
  Settings                 User-configurable and persisted
  Performance              Profile representative gameplay scenes

Renderer selection must be validated against the project's minimum
supported hardware and target operating systems. The live project runs
GL Compatibility (Godot 4.8) on GTX 950M-class hardware; it is the
validated baseline for all Low--Ultra presets. Forward+ is a deferred
optional upgrade gated by hardware profiling and is not a runtime
preset switch. Full rationale and revisit triggers:
`docs/Renderer_Choice_GLCompatibility_vs_ForwardPlus.md`.

## 3. Division of Responsibilities

### 3.1 Blender -- Asset Production

Blender is responsible for authoring reusable 3D content:

-   Buildings, castles, walls, towers, gates, bridges, and props.
-   Terrain decoration meshes, rocks, trees, bushes, and modular
    vegetation.
-   Soldiers, civilians, animals, weapons, armor, shields, and
    equipment.
-   UV layouts and mesh preparation.
-   Rigging, skinning, and animation.
-   High-detail source meshes and optimized game meshes.
-   Baking maps such as normal, ambient occlusion, and curvature where
    useful.
-   Preparing LOD variants and collision proxies when appropriate.

Blender is not the runtime game engine. Runtime behavior, world
simulation, dynamic placement, combat, and graphics settings belong in
Godot.

### 3.2 Godot -- Runtime and Rendering

Godot is responsible for:

-   Importing and instantiating assets.
-   Procedural world generation and terrain presentation.
-   Runtime materials and shader parameters.
-   Lighting, shadows, fog, sky, and post-processing.
-   Weather and seasonal visual changes.
-   LOD selection, visibility, and instancing.
-   Character animation playback and equipment attachment.
-   Particles, fire, smoke, dust, impacts, and other effects.
-   Graphics settings, quality presets, and performance monitoring.

The full split and hand-off contract are in
`Medieval_Dominion_Design_Decisions.md`, section 2.

## 4. Blender-to-Godot Asset Pipeline

### 4.1 Standard Export Format

Use glTF 2.0, preferably GLB for self-contained assets, unless a
specific asset pipeline requires separate files.

The export pipeline must be tested with the exact Blender and Godot
versions used by the project.

Expected transferable data includes:

-   Mesh geometry.
-   UV coordinates.
-   PBR-compatible materials and textures.
-   Skeletons and skin weights.
-   Animation clips.
-   Node hierarchy and transforms.

Do not assume that every Blender node, procedural material, modifier, or
simulation transfers directly. Bake or recreate unsupported effects
using Godot-compatible materials, textures, shaders, or runtime systems.

### 4.2 Export Checklist

Before exporting an asset:

1.  Apply or validate object transforms.
2.  Use consistent real-world scale and units.
3.  Check object origins and pivot placement.
4.  Ensure normals and smoothing are correct.
5.  Validate UV maps and texture assignments.
6.  Remove hidden, unused, or unnecessary geometry.
7.  Check material names and texture paths.
8.  Verify skeleton and animation naming.
9.  Check mesh orientation and forward-axis conventions.
10. Export a test GLB and inspect it in Godot.

### 4.3 Naming Conventions

Use predictable names that identify asset type and variant.

Examples:

``` text
BLD_Castle_Wall_Stone_A
BLD_House_Timber_Small_A
CHR_Soldier_Infantry_Base
CHR_Civilian_Farmer_A
ANM_Soldier_Walk
ANM_Soldier_Attack_Sword
WPN_Sword_Infantry_A
ARM_Helmet_Iron_A
VEG_Tree_Oak_A
VEG_Bush_Forest_A
ENV_Rock_Cliff_A
VFX_Fire_Small_A
MAT_Stone_Masonry_A
TEX_Stone_Masonry_A_Albedo
```

Use stable identifiers for assets referenced by scenes, resources, or
gameplay data. Renaming an asset must include checking all references.

## 5. Asset Categories and Production Standards

### 5.1 Buildings and Architecture

Build architecture from reusable modular parts where this improves
variation and construction flexibility.

Recommended categories:

-   Foundations and floors.
-   Wall segments and corners.
-   Doors, gates, and windows.
-   Roof modules.
-   Towers and defensive components.
-   Interior and exterior props.
-   Damage-state variants.
-   Construction-stage variants, if required by gameplay.

Buildings must have consistent dimensions, grid or placement
conventions, origins, collision proxies, and attachment points.

Avoid excessive geometric detail on surfaces that will rarely be visible
at the isometric camera distance. Use textures and normal maps for small
surface features.

### 5.2 Soldiers and Equipment

Soldiers must support the game's equipment customization design.

Recommended separation:

-   Character body and skeleton.
-   Head and optional visual variants.
-   Armor components.
-   Helmet.
-   Shield.
-   Primary weapon.
-   Secondary equipment.
-   Attachment sockets.
-   Animation set.

Equipment should be attachable through stable skeleton sockets or a
documented attachment hierarchy. Equipment combinations must be tested
for clipping, incorrect scale, and animation conflicts.

Use shared skeletons and animation sets where practical. Do not create a
unique expensive material or skeleton for every soldier unless
necessary.

### 5.3 Civilians and Workers

Workers are individual characters in the world. Their visual system
should support:

-   Profession-specific clothing and props.
-   Walking and working animations.
-   Carrying appropriate tools or resources.
-   Shared base meshes and animation resources where practical.
-   Distance-based animation and visual detail reduction.

Visual simplification at distance must not remove the worker from the
simulation or alter their job.

### 5.4 Animals

Animal assets should support the game's animal system:

-   Distinct animal species.
-   Male/female visual variants only where needed and appropriate.
-   Idle, locomotion, feeding, and other required animations.
-   Shared materials and skeletons where possible.
-   LODs and distance-based animation updates.

### 5.5 Environment and Vegetation

Create reusable assets for:

-   Trees and tree clusters.
-   Bushes, grass, flowers, and crops.
-   Rocks and cliffs.
-   Fences, logs, and environmental props.
-   Biome-specific decoration.

Use instancing for repeated objects. Vegetation distribution must be
compatible with procedural map generation and must respect gameplay
constraints such as building placement, navigation, and resource
harvesting.

## 6. PBR Material Standard

Use a consistent metallic-roughness PBR workflow.

Typical material maps:

-   Base Color / Albedo.
-   Normal.
-   Roughness.
-   Metallic, when relevant.
-   Ambient Occlusion, where useful and correctly authored.

Material guidance:

-   Stone should generally be rough and non-metallic.
-   Wood should show grain and wear without excessive gloss.
-   Iron and steel should use metallic response with realistic roughness
    variation.
-   Leather and cloth should remain visually distinct.
-   Mud and wet surfaces may use lower roughness, but avoid making all
    wet terrain mirror-like.
-   Roof materials should vary naturally without excessive texture
    repetition.

Use texture atlases or shared materials where they reduce draw calls
without creating impractical workflows. Avoid creating many nearly
identical materials with unique parameters.

## 7. Texture Resolution and Memory Policy

Texture resolution should be selected by asset importance, physical
coverage, camera distance, and memory budget---not by a universal
maximum.

Suggested starting guidelines for desktop assets:

  Asset class                               Typical starting resolution
  --------------------------------------- -----------------------------
  Small props                                                   512--1K
  Common building modules                                        1K--2K
  Hero buildings / important structures              2K, selectively 4K
  Character materials                           1K--2K per material set
  Small weapons and accessories                                 512--1K
  Terrain material tiles                            1K--2K per tile set
  Distant or minor vegetation                                   256--1K

These are initial authoring guidelines, not fixed requirements. Use
mipmaps, compression, texture reuse, and platform testing. Avoid loading
large unique textures for numerous minor assets.

## 8. LOD and Distance-Based Rendering

Create a consistent LOD policy for high-impact assets.

Suggested levels:

-   **LOD0:** Full-detail mesh for close views.
-   **LOD1:** Reduced geometry and material complexity.
-   **LOD2:** Simplified silhouette and fewer material sections.
-   **LOD3 / Impostor:** Very low-detail representation or billboard
    where suitable.
-   **Culled:** Not rendered when outside visibility or relevance
    thresholds.

LOD transitions must avoid noticeable popping. Use cross-fading only
where supported and affordable.

LOD should be configured by asset category. A large castle, a soldier, a
tree, and a small prop should not necessarily use the same distance
thresholds.

For characters, also consider animation update distance and shadow
distance. Distant units must remain represented in gameplay and
simulation even if their visual update rate is reduced.

## 9. Rendering and Performance Strategy

### 9.1 Repeated Objects

Use `MultiMeshInstance3D` for suitable repeated objects, such as:

-   Grass and small vegetation.
-   Repeated decorative rocks.
-   Forest trees when interaction requirements allow.
-   Repeated static environmental props.

Do not use MultiMesh for objects that require independent scene
behavior, complex interaction, or per-instance animation unless the
implementation explicitly supports those needs.

### 9.2 Culling and Visibility

Use:

-   Frustum culling.
-   Occlusion culling where it benefits the scene.
-   Visibility ranges.
-   Distance-based shadow reduction.
-   Chunk-based visibility for large maps.
-   Efficient scene organization.

Occlusion culling must be profiled in actual gameplay scenes. Large open
landscapes may benefit less than dense settlements.

### 9.3 Large Procedural Maps

Divide the world into manageable spatial chunks or regions.

Each chunk should have clear ownership of:

-   Static environment visuals.
-   Vegetation instances.
-   Local props.
-   Terrain visual resources.
-   Visibility and loading state.

World streaming must not unload authoritative gameplay state. Rendering
resources may be loaded or unloaded independently from simulation data.

### 9.4 CPU and GPU Workloads

Profile both CPU and GPU. A strategy game can become CPU-bound due to
many characters, animation updates, visibility checks, and scene nodes
even when rendering is optimized.

Prefer:

-   Shared meshes and materials.
-   Reduced unnecessary node counts.
-   Batched repeated geometry.
-   Distance-based animation updates.
-   Efficient particle limits.
-   Avoiding excessive real-time lights.
-   Avoiding unnecessarily large shadow maps.
-   Reusing resources rather than duplicating them.

Graphics optimization must not be used as a substitute for optimizing
simulation and AI.

## 10. Lighting, Shadows, and Environment

Use a coherent lighting model across biomes and times of day.

Core features:

-   Directional sunlight.
-   Environment lighting and sky.
-   Carefully configured shadow maps.
-   Ambient occlusion where useful.
-   Local lights for torches, fires, and interiors.
-   Depth fog (GL Compatibility has no volumetric fog).
-   Exposure and color management.

Use baked lighting for suitable static scenes or interiors when it
provides a clear performance benefit. Use real-time lighting where
dynamic gameplay requires it.

Do not enable every expensive lighting feature globally. Configure
quality by preset and validate the visual result in settlements,
forests, open terrain, and battles.

## 11. Weather and Seasonal Presentation

Weather and seasons should be implemented as scalable visual systems.

Possible visual conditions:

-   Clear and cloudy skies.
-   Rain and heavy rain.
-   Fog.
-   Snow and snowstorms.
-   Seasonal vegetation and ground appearance.

The visual system may control:

-   Sky and cloud appearance.
-   Lighting and environment parameters.
-   Rain and snow particles.
-   Wetness and snow material parameters.
-   Wind animation.
-   Fog density and color.

Gameplay consequences such as crop growth, movement penalties, or
resource changes belong to the simulation systems, not the graphics
manager. Graphics settings must not change those rules.

## 12. Water

Use a water solution appropriate to the scale and visibility of each
water body.

Features may include:

-   Animated surface normals.
-   Depth and shoreline coloring.
-   Controlled reflections.
-   Refraction where affordable.
-   Foam or shoreline detail where useful.

Avoid expensive planar reflections across every water surface. Use
simpler reflection approaches for distant or minor water bodies.

## 13. Fire, Smoke, Combat, and Destruction Effects

Create reusable, budgeted effects for:

-   Torches and fireplaces.
-   Burning buildings.
-   Smoke and dust.
-   Weapon impacts.
-   Projectile trails.
-   Sparks and debris.
-   Siege impacts.
-   Footstep dust and mud.
-   Building damage and rubble.

Effects should be readable from the isometric camera and should not
obscure units, selection indicators, or important combat information.

For destruction, use predefined damage stages, mesh swaps, material
changes, or modular debris where appropriate. Avoid expensive real-time
destruction simulation for every object.

The visual damage state must be driven by the existing gameplay damage
state. The graphics system must not independently determine building
health or combat results.

## 14. Isometric Camera Readability

The isometric camera is a core design constraint.

Ensure:

-   Units remain distinguishable at normal gameplay zoom.
-   Buildings do not hide critical units without a visibility solution.
-   Shadows do not obscure selection or movement indicators.
-   Fog does not hide tactical information.
-   Effects remain restrained during large battles.
-   Camera zoom does not expose unfinished LODs or texture repetition.
-   Important gameplay overlays remain legible.

Use selective building fade or roof hiding only if compatible with the
existing camera and building systems.

Motion blur should remain disabled by default for the strategy camera
because it can reduce tactical readability.

## 15. Scalable Graphics Presets

Provide four presets. Presets are starting configurations and must be
tuned through profiling on representative hardware.

  --------------------------------------------------------------------------
  Setting        Low            Medium         High           Ultra
  -------------- -------------- -------------- -------------- --------------
  Render scale   Reduced option Balanced       Native default Native /
                                                              optional
                                                              higher

  Texture        Low            Medium         High           Highest
  quality                                                     supported

  Shadow quality Low / limited  Medium         High           Highest tested

  Shadow         Short          Medium         Long           Longest tested
  distance                                                    

  Vegetation     Low            Medium         High           Highest tested
  density                                                     

  LOD transition Early          Balanced       Later          Latest tested

  Ambient        Off / low      Low            High           High
  occlusion                                                   

  Depth fog      Low            Medium         High           High

  Water quality  Low            Medium         High           High

  Particle       Low            Medium         High           Highest tested
  density                                                     

  Effects        Reduced        Balanced       High           High
  quality                                                     

  Reflections    Simplified     Simplified     Selective      Selective high
  --------------------------------------------------------------------------

The Ultra preset must not disable sensible performance safeguards. The
Low preset must preserve gameplay clarity and must not remove important
gameplay feedback.

### 15.1 User-Configurable Settings

Players should be able to change:

-   Overall quality preset.
-   Resolution.
-   Window mode.
-   VSync.
-   Render scale.
-   Texture quality.
-   Shadow quality and distance.
-   Vegetation density.
-   Effects and particle quality.
-   Ambient occlusion.
-   Fog quality.
-   Water quality.
-   Anti-aliasing, where supported.

Save settings in the project's standard user configuration location.
Apply settings safely and provide a way to restore defaults.

### 15.2 Automatic Hardware Detection

On first launch, the game may inspect available hardware information and
recommend a preset.

Automatic detection must be conservative and must not assume that a GPU
name alone predicts performance. Provide manual override and allow
players to change settings at any time.

An optional performance test can be used to refine the recommendation.

## 16. Graphics System Code Organization

Suggested modular organization:

``` text
Graphics/
├── Core/
│   ├── GraphicsManager.gd
│   ├── GraphicsSettings.gd
│   ├── QualityPresets.gd
│   └── GraphicsCapabilities.gd
├── Rendering/
│   ├── ResolutionManager.gd
│   ├── ShadowManager.gd
│   ├── LODManager.gd
│   ├── VisibilityManager.gd
│   └── EnvironmentManager.gd
├── World/
│   ├── VegetationManager.gd
│   ├── TerrainVisualManager.gd
│   ├── WeatherVisualManager.gd
│   └── WaterManager.gd
├── Characters/
│   ├── CharacterVisualManager.gd
│   ├── EquipmentVisualManager.gd
│   └── AnimationDistanceManager.gd
├── Effects/
│   ├── EffectsManager.gd
│   ├── ParticleBudgetManager.gd
│   └── DestructionVisualManager.gd
└── Diagnostics/
    ├── PerformanceMonitor.gd
    └── GraphicsDebugOverlay.gd
```

This is a proposed organization. Integrate it into the existing project
structure rather than duplicating managers or creating competing
systems. Use autoload singletons only for genuinely global services.

## 17. Performance Budgets and Validation

Do not define success only by a target FPS in an empty scene.

Create repeatable test scenes:

1.  Open terrain with long viewing distance.
2.  Dense forest.
3.  Small village.
4.  Large settlement with many buildings.
5.  Large military formation.
6.  Active battlefield with smoke, fire, and projectiles.
7.  Mixed scene containing civilians, animals, buildings, and
    vegetation.

Measure:

-   Average frame time.
-   Frame-time spikes and 1% lows.
-   CPU frame time.
-   GPU frame time.
-   Draw calls and rendered objects.
-   Visible instances.
-   Memory usage.
-   Texture memory.
-   Animation and particle costs.

Initial frame-rate goals:

  Target class                       Initial goal
  -------------------------------- --------------
  Entry-level / ordinary desktop       30--60 FPS
  Mid-range gaming PC                      60 FPS
  High-end gaming PC                  60--120 FPS

These are goals, not guarantees. Define minimum hardware specifications
only after profiling representative builds.

Use frame time as the primary performance metric:

-   30 FPS ≈ 33.3 ms per frame.
-   60 FPS ≈ 16.7 ms per frame.
-   120 FPS ≈ 8.3 ms per frame.

Avoid optimizing based on a single average FPS number. Investigate
stutters and worst-case scenes.

## 18. Quality Assurance Checklist

Before accepting a graphics feature:

-   [ ] Works in the selected Godot renderer.
-   [ ] Imports correctly from the approved Blender export pipeline.
-   [ ] Uses appropriate scale, pivots, normals, and material settings.
-   [ ] Works with procedural map generation.
-   [ ] Has appropriate LOD or visibility behavior.
-   [ ] Does not break character equipment customization.
-   [ ] Does not change simulation or combat rules.
-   [ ] Remains readable from the isometric camera.
-   [ ] Has a tested fallback for lower quality presets.
-   [ ] Has been profiled in a representative scene.
-   [ ] Does not create persistent material, texture, or memory leaks.
-   [ ] Has no missing resources or broken references.

## 19. Recommended Implementation Phases

Implement the architecture incrementally.

### Phase 1 -- Technical Foundation

-   Inspect the existing Godot project.
-   Confirm engine version and renderer.
-   Establish Blender export conventions.
-   Create a small asset test library.
-   Validate GLB import behavior.
-   Establish baseline performance measurements.

### Phase 2 -- Environment Prototype

Build one representative test region containing:

-   Terrain.
-   Grass and trees.
-   Rocks.
-   A road.
-   A river or pond.
-   A small settlement.
-   One castle or defensive structure.

Validate materials, lighting, LOD, and camera readability.

### Phase 3 -- Character and Equipment Pipeline

-   Create one soldier base model.
-   Add a shared skeleton and animation set.
-   Implement equipment attachment points.
-   Test multiple armor and weapon combinations.
-   Create one civilian and one animal.
-   Validate distance-based visual updates.

### Phase 4 -- Rendering and Environment Systems

-   Implement lighting and shadows.
-   Add atmospheric effects.
-   Add weather and seasonal visuals.
-   Implement water.
-   Add fire, smoke, and battlefield effects.

### Phase 5 -- Quality Presets

-   Implement Low, Medium, High, and Ultra.
-   Add user-configurable settings.
-   Add conservative hardware-based recommendations.
-   Validate every preset in the same benchmark scenes.

### Phase 6 -- Optimization and Production

-   Profile large settlements and battles.
-   Tune LOD and instancing.
-   Reduce CPU and GPU bottlenecks.
-   Validate memory use and streaming.
-   Document asset budgets and production rules.
-   Lock the pipeline before large-scale asset production.

## 20. Final Production Principles

1.  Gameplay readability is more important than cinematic effects.
2.  Visual quality must scale across hardware classes.
3.  Blender assets must follow a consistent export and naming standard.
4.  Godot must own runtime rendering and visual behavior.
5.  Large procedural maps require LOD, culling, instancing, and spatial
    organization.
6.  Character equipment customization must be supported by the asset
    pipeline.
7.  Graphics optimizations must never alter authoritative gameplay
    simulation.
8.  Expensive effects must be selective and configurable.
9.  All major features must be tested in real gameplay scenes.
10. Do not mass-produce assets until the vertical-slice pipeline has
    been validated.

------------------------------------------------------------------------

## Final Target

Medieval Dominion should deliver a cohesive, realistic medieval world
with detailed architecture, terrain, vegetation, characters, equipment,
animals, weather, and battles.

The same content pipeline must support Low through Ultra quality
settings while preserving the game's isometric readability, large-scale
simulation, and procedural world architecture.

**The production standard is not maximum graphical complexity
everywhere. It is the highest practical visual quality that remains
scalable, readable, maintainable, and performant.**
