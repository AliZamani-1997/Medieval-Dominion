# shaders

Godot shader files for visual-only effects (S13). Shaders never touch simulation state.

## Contents

- `water.gdshader` — animated water surface (`spatial`): vertex waves and a moving ripple pattern between deep and shallow colours; loaded by `WaterMaterial` for the village pond and the region lake.

## Conventions

- Shaders are visual only; gameplay state never depends on them.
- `scripts/world/water_material.gd` builds the shared `ShaderMaterial`; tune colours and wave parameters there or through material uniforms.
