# assets

Imported game assets used by the Godot project (`res://assets/`).

## Contents

- `models/` — GLB models exported from Blender and committed for the initial M00 scene. See [models/README.md](models/README.md).

## Conventions

- Assets come from Blender generators in `tools/blender/` (GLB, 1 unit = 1 m, pivot on ground, no ground plate/camera/lights).
- Large batch exports go to `export/` (git-ignored, Godot-ignored via `.gdignore`); only the curated subset needed by the project is copied here.
