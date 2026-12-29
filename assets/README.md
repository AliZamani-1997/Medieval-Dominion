# assets

Imported game assets used by the Godot project (`res://assets/`).

## Contents

- `models/` — GLB models exported from Blender and committed for the initial M00 scene. See [models/README.md](models/README.md).
- `ui/` — interface assets: the SVG icon family used by menus, HUD and panels (M07). See [ui/README.md](ui/README.md).

## Conventions

- 3D assets come from Blender generators in `tools/blender/` (GLB, 1 unit = 1 m, pivot on ground, no ground plate/camera/lights).
- UI icons are hand-authored 64x64 white SVGs (vector, tinted in code); they are not Blender assets.
- Large batch exports go to `export/` (git-ignored, Godot-ignored via `.gdignore`); only the curated subset needed by the project is copied here.
